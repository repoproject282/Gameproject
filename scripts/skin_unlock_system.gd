extends Node
## Persistent cosmetic progression, rarity catalog and 3D suit/effect application.
signal profile_changed

const PROFILE_PATH := "user://hero_skin_profile.json"
const SKINS := [
	{"id":"founder","name":"Meridian Vanguard","rarity":"Starter","primary":Color(0.055,0.16,0.48),"secondary":Color(0.62,0.045,0.085),"energy":Color(0.12,0.82,1.0),"accent":Color(1.0,0.62,0.08),"glow":0.18,"effect":0,"missions":0,"combat":0,"flight":0},
	{"id":"street_phantom","name":"Street Phantom","rarity":"Rare","primary":Color(0.035,0.055,0.11),"secondary":Color(0.18,0.24,0.34),"energy":Color(0.35,0.95,0.82),"accent":Color(0.55,0.72,0.9),"glow":0.28,"effect":0,"missions":1,"combat":0,"flight":0},
	{"id":"solar_surge","name":"Solar Surge","rarity":"Epic","primary":Color(0.72,0.19,0.035),"secondary":Color(1.0,0.48,0.06),"energy":Color(1.0,0.88,0.24),"accent":Color(1.0,0.98,0.72),"glow":0.42,"effect":1,"missions":3,"combat":10,"flight":0},
	{"id":"storm_breaker","name":"Storm Breaker","rarity":"Legendary","primary":Color(0.08,0.22,0.42),"secondary":Color(0.20,0.62,0.82),"energy":Color(0.55,0.92,1.0),"accent":Color(0.78,0.92,1.0),"glow":0.58,"effect":1,"missions":6,"combat":25,"flight":1000},
	{"id":"void_emperor","name":"Void Emperor","rarity":"Mythic","primary":Color(0.12,0.035,0.24),"secondary":Color(0.36,0.08,0.62),"energy":Color(0.92,0.24,1.0),"accent":Color(0.25,0.95,1.0),"glow":0.85,"effect":2,"missions":12,"combat":60,"flight":3500},
	{"id":"genesis_ascendant","name":"Genesis Ascendant","rarity":"Transcendent","primary":Color(0.12,0.16,0.25),"secondary":Color(0.58,0.72,0.92),"energy":Color(1.0,0.94,0.68),"accent":Color(0.55,1.0,0.92),"glow":1.0,"effect":3,"missions":20,"combat":150,"flight":9000}
]

var hero: Node3D
var unlocked: Array[String] = ["founder"]
var equipped_id := "founder"
var missions_completed := 0
var combat_actions := 0
var flight_distance := 0.0
var _save_path := PROFILE_PATH
var _last_saved_combat_actions := 0
var _last_saved_flight_distance := 0.0
var _profile_recovery_pending := false
const COMBAT_SAVE_INTERVAL := 5
const FLIGHT_SAVE_INTERVAL := 100.0
const FREE_UNLOCKS_FOR_DEBUG_BUILDS := true

func configure(owner: Node3D) -> void:
	hero = owner
	_save_path = "user://hero_skin_profile_debug.json" if OS.is_debug_build() else PROFILE_PATH
	_load_profile()
	_apply_equipped()
	_evaluate_unlocks()

func record_mission_completed() -> void:
	missions_completed += 1
	_evaluate_unlocks()
	_save_profile()

func record_combat_action(amount: int = 1) -> void:
	combat_actions += maxi(0, amount)
	_evaluate_unlocks()
	if combat_actions - _last_saved_combat_actions >= COMBAT_SAVE_INTERVAL:
		_save_profile()

func record_flight_distance(metres: float) -> void:
	flight_distance += maxf(0.0, metres)
	if flight_distance - _last_saved_flight_distance >= FLIGHT_SAVE_INTERVAL:
		_evaluate_unlocks()
		_save_profile()

func _evaluate_unlocks() -> void:
	var changed := false
	if FREE_UNLOCKS_FOR_DEBUG_BUILDS and OS.is_debug_build():
		for skin in SKINS:
			var debug_id := str(skin["id"])
			if not unlocked.has(debug_id):
				unlocked.append(debug_id)
				changed = true
		if changed:
			_save_profile()
			profile_changed.emit()
		print("SKIN_TEST_MODE=ALL_COSMETICS_FREE")
		return
	for skin in SKINS:
		var skin_id: String = skin["id"]
		if unlocked.has(skin_id):
			continue
		if missions_completed >= int(skin["missions"]) and combat_actions >= int(skin["combat"]) and flight_distance >= float(skin["flight"]):
			unlocked.append(skin_id)
			changed = true
			print("SKIN_UNLOCKED=%s" % skin_id)
	if changed:
		_save_profile()
		profile_changed.emit()

func equip_skin(skin_id: String) -> bool:
	if not unlocked.has(skin_id):
		return false
	var skin := _find_skin(skin_id)
	if skin.is_empty():
		return false
	equipped_id = skin_id
	_apply_skin(skin)
	_save_profile()
	profile_changed.emit()
	return true

func _apply_equipped() -> void:
	var skin := _find_skin(equipped_id)
	if skin.is_empty() or not unlocked.has(equipped_id):
		equipped_id = "founder"
		skin = _find_skin(equipped_id)
	_apply_skin(skin)

func _apply_skin(skin: Dictionary) -> void:
	if hero != null and hero.has_method("apply_skin_visuals"):
		hero.call("apply_skin_visuals", skin)

func _find_skin(skin_id: String) -> Dictionary:
	for skin in SKINS:
		if skin["id"] == skin_id:
			return skin
	return {}

func get_catalog() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for skin in SKINS:
		var entry: Dictionary = skin.duplicate()
		entry["unlocked"] = unlocked.has(str(skin["id"]))
		entry["equipped"] = equipped_id == str(skin["id"])
		result.append(entry)
	return result

func get_progress_text() -> String:
	return "MISSIONS %d  •  COMBAT %d  •  FLIGHT %dm" % [missions_completed, combat_actions, roundi(flight_distance)]

func _save_profile() -> void:
	var payload := {
		"version": 1,
		"unlocked": unlocked,
		"equipped": equipped_id,
		"missions": missions_completed,
		"combat": combat_actions,
		"flight_distance": flight_distance
	}
	payload["integrity_sha256"] = _checksum_payload(payload)
	var temporary_path := _save_path + ".tmp"
	var backup_path := _save_path + ".bak"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_warning("Skin profile temporary save failed: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(payload))
	file.flush()
	file.close()

	if _profile_recovery_pending:
		if FileAccess.file_exists(_save_path):
			var remove_primary_error := DirAccess.remove_absolute(_save_path)
			if remove_primary_error != OK:
				push_warning("Skin profile recovery could not replace the damaged primary file.")
				DirAccess.remove_absolute(temporary_path)
				return
	elif FileAccess.file_exists(_save_path):
		if FileAccess.file_exists(backup_path):
			var remove_backup_error := DirAccess.remove_absolute(backup_path)
			if remove_backup_error != OK:
				push_warning("Skin profile could not rotate its previous backup: " + error_string(remove_backup_error))
				DirAccess.remove_absolute(temporary_path)
				return
		var rotate_error := DirAccess.rename_absolute(_save_path, backup_path)
		if rotate_error != OK:
			push_warning("Skin profile could not preserve its previous version: " + error_string(rotate_error))
			DirAccess.remove_absolute(temporary_path)
			return

	var promote_error := DirAccess.rename_absolute(temporary_path, _save_path)
	if promote_error != OK:
		if not FileAccess.file_exists(_save_path) and FileAccess.file_exists(backup_path):
			var restore_error := DirAccess.copy_absolute(backup_path, _save_path)
			if restore_error != OK:
				push_warning("Skin profile backup restore failed: " + error_string(restore_error))
		push_warning("Skin profile could not promote its temporary save: " + error_string(promote_error))
		DirAccess.remove_absolute(temporary_path)
		return

	_profile_recovery_pending = false
	_last_saved_combat_actions = combat_actions
	_last_saved_flight_distance = flight_distance

func _read_profile_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	if int(parsed.get("version", 0)) != 1:
		return {}
	var integrity_value: Variant = parsed.get("integrity_sha256", null)
	if integrity_value != null:
		var integrity_payload: Dictionary = parsed.duplicate(true)
		integrity_payload.erase("integrity_sha256")
		var expected_digest := str(integrity_value).to_lower()
		if expected_digest.length() != 64 or expected_digest != _checksum_payload(integrity_payload):
			push_warning("Skin profile integrity mismatch; attempting its backup.")
			return {}
	return parsed


func _load_profile() -> void:
	var backup_path := _save_path + ".bak"
	var primary_exists := FileAccess.file_exists(_save_path)
	var payload := _read_profile_file(_save_path)
	if payload.is_empty():
		var backup_payload := _read_profile_file(backup_path)
		if backup_payload.is_empty():
			if primary_exists or FileAccess.file_exists(backup_path):
				push_warning("Skin profile and backup are invalid; using safe defaults.")
			return
		payload = backup_payload
		_profile_recovery_pending = true
		if primary_exists:
			var remove_primary_error := DirAccess.remove_absolute(_save_path)
			if remove_primary_error != OK:
				push_warning("Recovered skin profile is loaded, but the damaged primary file could not be removed.")
		if not FileAccess.file_exists(_save_path):
			var restore_error := DirAccess.copy_absolute(backup_path, _save_path)
			if restore_error == OK:
				_profile_recovery_pending = false
			else:
				push_warning("Recovered skin profile is loaded; primary-file repair failed: " + error_string(restore_error))

	var saved_ids: Array[String] = ["founder"]
	var saved_unlocked: Variant = payload.get("unlocked", [])
	if saved_unlocked is Array:
		for value in saved_unlocked:
			var skin_id := str(value)
			if not _find_skin(skin_id).is_empty() and not saved_ids.has(skin_id):
				saved_ids.append(skin_id)
	unlocked = saved_ids
	missions_completed = maxi(0, int(payload.get("missions", 0)))
	combat_actions = maxi(0, int(payload.get("combat", 0)))
	flight_distance = maxf(0.0, float(payload.get("flight_distance", 0.0)))
	_last_saved_combat_actions = combat_actions
	_last_saved_flight_distance = flight_distance
	var requested := str(payload.get("equipped", "founder"))
	equipped_id = requested if unlocked.has(requested) else "founder"

static func _checksum_payload(payload: Dictionary) -> String:
	var normalized: Variant = JSON.parse_string(JSON.stringify(payload))
	var canonical := _canonical_json(normalized)
	var context := HashingContext.new()
	var start_error := context.start(HashingContext.HASH_SHA256)
	if start_error != OK:
		push_error("Unable to initialize skin profile integrity hashing: " + error_string(start_error))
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
