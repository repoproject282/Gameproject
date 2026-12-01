extends SceneTree
## Headless regression test for slot identity, round-trip isolation, and recovery.
const SaveManager = preload("res://scripts/save_manager.gd")
const TEST_PATH := "user://qa_save_recovery_test.json"
const EXPECTED_SLOT := "qa_expected"
const SLOT_A := "qa_roundtrip_a"
const SLOT_B := "qa_roundtrip_b"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: int = 0
	failures += _check_wrong_slot_fallback()
	failures += _check_invalid_payload_fallback()
	failures += _check_slot_round_trip_and_isolation()
	failures += _check_invalid_slot_rejection()
	_cleanup()
	if failures == 0:
		print("SAVE_RECOVERY_QA: PASS (4 regression cases)")
	else:
		push_error("SAVE_RECOVERY_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_wrong_slot_fallback() -> int:
	_write(TEST_PATH, {"version": 1, "slot": "qa_wrong", "payload": {"marker": "primary"}})
	_write(TEST_PATH + ".bak", {"version": 1, "slot": EXPECTED_SLOT, "payload": {"marker": "backup"}})
	var loaded: Dictionary = SaveManager.load_profile(TEST_PATH, SaveManager.SAVE_VERSION, EXPECTED_SLOT)
	var data: Dictionary = loaded.get("data", {})
	var passed: bool = bool(loaded.get("used_backup", false)) and str(data.get("slot", "")) == EXPECTED_SLOT and str(data.get("payload", {}).get("marker", "")) == "backup"
	if not passed:
		push_error("Wrong-slot primary did not recover the matching backup.")
	return 0 if passed else 1

func _check_invalid_payload_fallback() -> int:
	_write(TEST_PATH, {"version": 1, "slot": EXPECTED_SLOT, "payload": "not a dictionary"})
	_write(TEST_PATH + ".bak", {"version": 1, "slot": EXPECTED_SLOT, "payload": {"marker": "valid_backup"}})
	var loaded: Dictionary = SaveManager.load_profile(TEST_PATH, SaveManager.SAVE_VERSION, EXPECTED_SLOT)
	var data: Dictionary = loaded.get("data", {})
	var passed: bool = bool(loaded.get("used_backup", false)) and typeof(data.get("payload", null)) == TYPE_DICTIONARY and str(data.get("payload", {}).get("marker", "")) == "valid_backup"
	if not passed:
		push_error("Invalid primary payload did not recover the valid backup.")
	return 0 if passed else 1

func _check_slot_round_trip_and_isolation() -> int:
	SaveManager.delete_slot(SLOT_A)
	SaveManager.delete_slot(SLOT_B)
	var save_a := SaveManager.save_slot(SLOT_A, {"hero_level": 3, "checkpoint": "rooftop"})
	var save_b := SaveManager.save_slot(SLOT_B, {"hero_level": 9, "checkpoint": "downtown"})
	var load_a := SaveManager.load_slot(SLOT_A)
	var load_b := SaveManager.load_slot(SLOT_B)
	var payload_a: Dictionary = load_a.get("payload", {})
	var payload_b: Dictionary = load_b.get("payload", {})
	var passed := bool(save_a.get("success", false)) and bool(save_b.get("success", false)) and not bool(load_a.get("used_backup", false)) and not bool(load_b.get("used_backup", false)) and int(payload_a.get("hero_level", -1)) == 3 and str(payload_a.get("checkpoint", "")) == "rooftop" and int(payload_b.get("hero_level", -1)) == 9 and str(payload_b.get("checkpoint", "")) == "downtown"
	if not passed:
		push_error("Save-slot round trip or cross-slot isolation failed.")
	print("SAVE_QA_SLOT_ISOLATION_CHECK=%s" % ["PASS" if passed else "FAIL"])
	return 0 if passed else 1

func _check_invalid_slot_rejection() -> int:
	var invalid_save := SaveManager.save_slot("../bad", {"hero_level": 1})
	var invalid_load := SaveManager.load_slot("../bad")
	var passed := not bool(invalid_save.get("success", true)) and str(invalid_load.get("error", "")).contains("invalid")
	if not passed:
		push_error("Invalid slot identifier was not rejected safely.")
	print("SAVE_QA_INVALID_SLOT_CHECK=%s" % ["PASS" if passed else "FAIL"])
	return 0 if passed else 1

func _write(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Unable to create QA fixture: " + path)
		return
	file.store_string(JSON.stringify(data))
	file.close()

func _cleanup() -> void:
	for path in [TEST_PATH, TEST_PATH + ".bak", TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveManager.delete_slot(SLOT_A)
	SaveManager.delete_slot(SLOT_B)
