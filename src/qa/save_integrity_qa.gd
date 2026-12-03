extends Node
## Isolated persistence contract test. Uses only disposable qa_* slots and always removes them.

const SaveManager = preload("res://scripts/save_manager.gd")
const TEST_SLOT := "qa_integrity"
const OVERSIZE_SLOT := "qa_large"
const CHECKSUM_SLOT := "qa_integrity_checksum"

func _ready() -> void:
	_run_integrity_checks()

func _run_integrity_checks() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	SaveManager.delete_slot(OVERSIZE_SLOT)
	SaveManager.delete_slot(CHECKSUM_SLOT)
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

	var passed := true
	for check in checks:
		passed = passed and bool(check.get("passed", false))
		print("SAVE_INTEGRITY_CHECK=%s|%s" % [str(check.get("name", "UNKNOWN")), "PASS" if bool(check.get("passed", false)) else "FAIL"])
	SaveManager.delete_slot(TEST_SLOT)
	SaveManager.delete_slot(OVERSIZE_SLOT)
	print("SAVE_INTEGRITY_RESULT=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	assert(passed, "Isolated save-integrity QA failed.")
