extends RefCounted
## Versioned JSON persistence with atomic replacement and a recoverable previous profile.

const SAVE_VERSION: int = 1
const SAVE_DIRECTORY: String = "user://saves"
const MAX_SAVE_FILE_BYTES: int = 2 * 1024 * 1024

static func get_slot_path(slot: String) -> String:
	var normalized_slot := slot.strip_edges().to_lower()
	var slot_pattern := RegEx.new()
	if slot_pattern.compile("^[a-z0-9_-]{1,24}$") != OK:
		return ""
	if slot_pattern.search(normalized_slot) == null:
		return ""
	return SAVE_DIRECTORY.path_join(normalized_slot + ".json")

static func save_slot(slot: String, payload: Dictionary) -> Dictionary:
	var path := get_slot_path(slot)
	if path.is_empty():
		return {"success": false, "error": "Save slot name is invalid.", "backup_updated": false}
	var envelope := {
		"version": SAVE_VERSION,
		"slot": slot.strip_edges().to_lower(),
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"payload": payload.duplicate(true),
		"integrity_sha256": _checksum_payload(payload)
	}
	return save_profile(path, envelope)

static func load_slot(slot: String) -> Dictionary:
	var path := get_slot_path(slot)
	if path.is_empty():
		return {"data": {}, "payload": {}, "used_backup": false, "error": "Save slot name is invalid."}
	var normalized_slot := slot.strip_edges().to_lower()
	var loaded := load_profile(path, SAVE_VERSION, normalized_slot)
	var envelope_value: Variant = loaded.get("data", {})
	if typeof(envelope_value) != TYPE_DICTIONARY:
		return {"data": {}, "payload": {}, "used_backup": false, "error": "Save slot envelope is invalid."}
	var envelope: Dictionary = envelope_value
	var payload_value: Variant = envelope.get("payload", {})
	if typeof(payload_value) != TYPE_DICTIONARY:
		return {"data": {}, "payload": {}, "used_backup": false, "error": "Save slot payload is invalid."}
	loaded["payload"] = payload_value.duplicate(true)
	loaded["integrity_verified"] = bool(loaded.get("integrity_verified", false))
	loaded["recovery_source"] = "backup" if bool(loaded.get("used_backup", false)) else "primary"
	loaded["recovery_notice"] = "Primary save was unreadable; previous backup restored." if bool(loaded.get("used_backup", false)) else ""
	return loaded

static func delete_slot(slot: String) -> bool:
	var path := get_slot_path(slot)
	if path.is_empty():
		return false
	var removed_all := true
	for candidate_path in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(candidate_path):
			var remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate_path))
			if remove_error != OK:
				removed_all = false
	return removed_all

static func save_profile(path: String, payload: Dictionary) -> Dictionary:
	if path.is_empty() or payload.is_empty():
		return {"success": false, "error": "Save path or payload is empty.", "backup_updated": false}
	if not payload.has("version"):
		return {"success": false, "error": "Save payload has no version field.", "backup_updated": false}

	var parent_directory := path.get_base_dir()
	if not parent_directory.is_empty() and parent_directory.begins_with("user://"):
		var directory_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_directory))
		if directory_error != OK:
			return {"success": false, "error": error_string(directory_error), "backup_updated": false}

	var serialized := JSON.stringify(payload)
	var serialized_bytes := serialized.to_utf8_buffer().size()
	if serialized_bytes > MAX_SAVE_FILE_BYTES:
		return {"success": false, "error": "Save exceeds the 2 MiB safety limit.", "backup_updated": false}
	var temporary_path := path + ".tmp"
	var backup_path := path + ".bak"
	var temporary_absolute := ProjectSettings.globalize_path(temporary_path)
	if FileAccess.file_exists(temporary_path):
		var stale_temp_error := DirAccess.remove_absolute(temporary_absolute)
		if stale_temp_error != OK:
			return {"success": false, "error": "Could not clear stale temporary save: " + error_string(stale_temp_error), "backup_updated": false}
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return {"success": false, "error": error_string(FileAccess.get_open_error()), "backup_updated": false}

	file.store_string(serialized)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		return {"success": false, "error": error_string(write_error), "backup_updated": false}

	var save_absolute := ProjectSettings.globalize_path(path)
	var backup_absolute := ProjectSettings.globalize_path(backup_path)
	var backup_updated := false

	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup_path):
			var remove_error := DirAccess.remove_absolute(backup_absolute)
			if remove_error != OK:
				DirAccess.remove_absolute(temporary_absolute)
				return {"success": false, "error": "Could not rotate recovery backup: " + error_string(remove_error), "backup_updated": false}
		var backup_error := DirAccess.rename_absolute(save_absolute, backup_absolute)
		if backup_error != OK:
			DirAccess.remove_absolute(temporary_absolute)
			return {"success": false, "error": "Could not preserve previous save: " + error_string(backup_error), "backup_updated": false}
		backup_updated = true

	var replace_error := DirAccess.rename_absolute(temporary_absolute, save_absolute)
	if replace_error != OK:
		if backup_updated and FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(backup_absolute, save_absolute)
		return {"success": false, "error": "Could not replace save file: " + error_string(replace_error), "backup_updated": false}

	return {"success": true, "error": "", "backup_updated": backup_updated}

static func get_slot_diagnostics(slot: String) -> Dictionary:
	var path := get_slot_path(slot)
	if path.is_empty():
		return {"valid_slot": false}
	return {
		"valid_slot": true,
		"primary_exists": FileAccess.file_exists(path),
		"backup_exists": FileAccess.file_exists(path + ".bak"),
		"temporary_exists": FileAccess.file_exists(path + ".tmp"),
		"primary_bytes": _get_file_size(path),
		"backup_bytes": _get_file_size(path + ".bak")
	}

static func _get_file_size(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return 0
	var size := file.get_length()
	file.close()
	return size

static func load_profile(path: String, supported_version: int, expected_slot: String = "") -> Dictionary:
	for candidate_path in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate_path):
			continue
		var file := FileAccess.open(candidate_path, FileAccess.READ)
		if file == null:
			continue
		if file.get_length() > MAX_SAVE_FILE_BYTES:
			file.close()
			push_warning("Save candidate exceeded the 2 MiB safety limit: " + candidate_path)
			continue
		var text_data := file.get_as_text()
		file.close()
		if text_data.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(text_data)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = parsed
		if int(data.get("version", 0)) != supported_version:
			continue
		if not expected_slot.is_empty() and str(data.get("slot", "")).strip_edges().to_lower() != expected_slot:
			continue
		if not expected_slot.is_empty() and typeof(data.get("payload", {})) != TYPE_DICTIONARY:
			continue
		var integrity_value: Variant = data.get("integrity_sha256", null)
		var integrity_verified := false
		if integrity_value != null:
			var integrity_payload: Variant = data.get("payload", null)
			if typeof(integrity_payload) != TYPE_DICTIONARY:
				continue
			var expected_digest := str(integrity_value).to_lower()
			if expected_digest.length() != 64 or expected_digest != _checksum_payload(integrity_payload):
				push_warning("Save integrity mismatch; trying the next recovery candidate: " + candidate_path)
				continue
			integrity_verified = true
		return {
			"data": data.duplicate(true),
			"used_backup": candidate_path != path,
			"integrity_verified": integrity_verified,
			"error": ""
		}
	return {
		"data": {},
		"used_backup": false,
		"error": "No readable save or compatible recovery backup was found."
	}

static func _checksum_payload(payload: Dictionary) -> String:
	var normalized: Variant = JSON.parse_string(JSON.stringify(payload))
	var canonical := _canonical_json(normalized)
	var context := HashingContext.new()
	var start_error := context.start(HashingContext.HASH_SHA256)
	if start_error != OK:
		push_error("Unable to initialize save integrity hashing: " + error_string(start_error))
		return ""
	context.update(canonical.to_utf8_buffer())
	return context.finish().hex_encode()

static func _canonical_json(value: Variant) -> String:
	if typeof(value) == TYPE_DICTIONARY:
		var source: Dictionary = value
		var keys: Array = source.keys()
		keys.sort()
		var fields: Array[String] = []
		for key in keys:
			var key_text := str(key)
			fields.append(JSON.stringify(key_text) + ":" + _canonical_json(source[key]))
		return "{" + ",".join(fields) + "}"
	if typeof(value) == TYPE_ARRAY:
		var entries: Array[String] = []
		for item in value:
			entries.append(_canonical_json(item))
		return "[" + ",".join(entries) + "]"
	return JSON.stringify(value)
