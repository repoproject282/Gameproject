extends Node
## Isolated persistence contract test. Uses only disposable qa_* slots and always removes them.

const SaveManager = preload("res://scripts/save_manager.gd")
const SkinUnlockSystem = preload("res://scripts/skin_unlock_system.gd")
const TEST_SLOT := "qa_integrity"
const OVERSIZE_SLOT := "qa_large"
const CHECKSUM_SLOT := "qa_integrity_checksum"
const SKIN_TEST_PATH := "user://qa_skin_profile_integrity.json"

func _ready() -> void:
	_run_integrity_checks()

func _run_integrity_checks() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	SaveManager.delete_slot(OVERSIZE_SLOT)
	SaveManager.delete_slot(CHECKSUM_SLOT)
	_cleanup_skin_profile_test()
	var checks: Array[Dictionary] = []
	var first := SaveManager.save_slot(TEST_SLOT, {"marker": 41, "profile": "first"})
	checks.append({"name":"first_atomic_write", "passed":bool(first.get("success", false))})
	var second := SaveManager.save_slot(TEST_SLOT, {"marker": 82, "profile": "second"})
	checks.append({"name":"previous_version_rotated", "passed":bool(second.get("success", false)) and bool(second.get("backup_updated", false))})

	var primary_path := SaveManager.get_slot_path(TEST_SLOT)
	var corrupt_file := FileAccess.open(primary_path, FileAccess.WRITE)
	var corruption_written := corrupt_file != null
	if corrupt_file != null:
		corrupt_file.store_string("{ definitely not valid JSON")
		corrupt_file.flush()
		corruption_written = corrupt_file.get_error() == OK
		corrupt_file.close()
	var recovered := SaveManager.load_slot(TEST_SLOT)
	var recovered_payload: Dictionary = recovered.get("payload", {})
	var backup_recovered := corruption_written and bool(recovered.get("used_backup", false))
	backup_recovered = backup_recovered and int(recovered_payload.get("marker", -1)) == 41
	backup_recovered = backup_recovered and str(recovered.get("recovery_source", "")) == "backup"
	backup_recovered = backup_recovered and not str(recovered.get("recovery_notice", "")).is_empty()
	checks.append({"name":"corrupt_primary_recovers_previous_backup", "passed":backup_recovered})

	var invalid_slot := SaveManager.save_slot("../invalid", {"marker": 1})
	checks.append({"name":"path_traversal_slot_rejected", "passed":not bool(invalid_slot.get("success", false))})
	var oversized_text := String("X").repeat(SaveManager.MAX_SAVE_FILE_BYTES + 64)
	var oversized := SaveManager.save_slot(OVERSIZE_SLOT, {"payload": oversized_text})
	checks.append({"name":"oversized_save_rejected_before_write", "passed":not bool(oversized.get("success", false)) and not FileAccess.file_exists(SaveManager.get_slot_path(OVERSIZE_SLOT))})

	var diagnostics := SaveManager.get_slot_diagnostics(TEST_SLOT)
	var diagnostics_valid := bool(diagnostics.get("valid_slot", false))
	diagnostics_valid = diagnostics_valid and bool(diagnostics.get("primary_exists", false)) and bool(diagnostics.get("backup_exists", false))
	checks.append({"name":"primary_and_backup_diagnostics", "passed":diagnostics_valid})
	checks.append({"name":"valid_json_payload_tampering_uses_backup", "passed":_check_checksum_rejects_tampering()})
	checks.append({"name":"skin_profile_integrity_recovers_previous_unlocks", "passed":_check_skin_profile_tampering_uses_backup()})

	var passed := true
	for check in checks:
		passed = passed and bool(check.get("passed", false))
		print("SAVE_INTEGRITY_CHECK=%s|%s" % [str(check.get("name", "UNKNOWN")), "PASS" if bool(check.get("passed", false)) else "FAIL"])
	SaveManager.delete_slot(TEST_SLOT)
	SaveManager.delete_slot(OVERSIZE_SLOT)
	_cleanup_skin_profile_test()
	print("SAVE_INTEGRITY_RESULT=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	assert(passed, "Isolated save-integrity QA failed.")

func _check_checksum_rejects_tampering() -> bool:
	SaveManager.delete_slot(CHECKSUM_SLOT)
	var first := SaveManager.save_slot(CHECKSUM_SLOT, {"marker": 51, "chapter": "opening"})
	var second := SaveManager.save_slot(CHECKSUM_SLOT, {"marker": 97, "chapter": "finale"})
	if not bool(first.get("success", false)) or not bool(second.get("success", false)):
		return false
	var path := SaveManager.get_slot_path(CHECKSUM_SLOT)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("payload", null)) != TYPE_DICTIONARY:
		return false
	var envelope: Dictionary = parsed
	var payload: Dictionary = envelope["payload"]
	payload["marker"] = 999
	envelope["payload"] = payload
	var tampered := FileAccess.open(path, FileAccess.WRITE)
	if tampered == null:
		return false
	tampered.store_string(JSON.stringify(envelope))
	tampered.flush()
	var write_ok := tampered.get_error() == OK
	tampered.close()
	if not write_ok:
		return false
	var recovered := SaveManager.load_slot(CHECKSUM_SLOT)
	var restored: Dictionary = recovered.get("payload", {})
	var passed := bool(recovered.get("used_backup", false))
	passed = passed and bool(recovered.get("integrity_verified", false))
	passed = passed and int(restored.get("marker", -1)) == 51
	print("SAVE_INTEGRITY_TAMPER_RECOVERY=%s|BACKUP=%s|VERIFIED=%s" % [
		"PASS" if passed else "FAIL",
		str(bool(recovered.get("used_backup", false))),
		str(bool(recovered.get("integrity_verified", false)))
	])
	SaveManager.delete_slot(CHECKSUM_SLOT)
	return passed

func _check_skin_profile_tampering_uses_backup() -> bool:
	_cleanup_skin_profile_test()
	var writer := SkinUnlockSystem.new()
	writer._save_path = SKIN_TEST_PATH
	writer.unlocked = ["founder", "street_phantom"]
	writer.equipped_id = "street_phantom"
	writer.missions_completed = 3
	writer.combat_actions = 1
	writer.flight_distance = 240.0
	writer._save_profile()
	writer.unlocked.append("solar_surge")
	writer.equipped_id = "solar_surge"
	writer.missions_completed = 4
	writer.combat_actions = 12
	writer.flight_distance = 480.0
	writer._save_profile()
	var file := FileAccess.open(SKIN_TEST_PATH, FileAccess.READ)
	if file == null:
		writer.free()
		_cleanup_skin_profile_test()
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		writer.free()
		_cleanup_skin_profile_test()
		return false
	var altered: Dictionary = parsed
	altered["missions"] = 999
	var tampered := FileAccess.open(SKIN_TEST_PATH, FileAccess.WRITE)
	if tampered == null:
		writer.free()
		_cleanup_skin_profile_test()
		return false
	tampered.store_string(JSON.stringify(altered))
	tampered.flush()
	var write_ok := tampered.get_error() == OK
	tampered.close()
	var reader := SkinUnlockSystem.new()
	reader._save_path = SKIN_TEST_PATH
	if write_ok:
		reader._load_profile()
	var passed := write_ok and reader.missions_completed == 3 and reader.equipped_id == "street_phantom"
	passed = passed and reader.unlocked.has("street_phantom") and not reader.unlocked.has("solar_surge")
	print("SKIN_PROFILE_TAMPER_RECOVERY=%s|PREVIOUS_UNLOCKS=%s|PREVIOUS_EQUIPPED=%s" % [
		"PASS" if passed else "FAIL",
		str(reader.unlocked.has("street_phantom")),
		reader.equipped_id
	])
	writer.free()
	reader.free()
	_cleanup_skin_profile_test()
	return passed

func _cleanup_skin_profile_test() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		var test_path: String = SKIN_TEST_PATH + str(suffix)
		if FileAccess.file_exists(test_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
