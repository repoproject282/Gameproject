extends Node
## Progression director for the original Meridian campaign and regional story briefings.

const SaveManager = preload("res://scripts/save_manager.gd")
const CityEmergencyDirector = preload("res://scripts/city_emergency_director.gd")
const CAMPAIGN_SAVE_SLOT := "campaign"
const REGIONAL_DESTINATION_IDS: Array[String] = [
	"new_york", "london", "tokyo", "paris", "sydney"
]
const DISCOVERED_LANDMARK_IDS: Array[String] = [
	"civic_spire", "helix_plaza", "foundry_row", "skyline_exchange", "central_station"
]
const SIDE_CONTRACT_IDS: Array[String] = [
	"foundry_relay", "helix_courier", "station_rescue",
	"civic_evacuation", "plaza_containment", "metro_tunnel_sweep",
	"skyline_intercept", "west_overlook_rescue", "eastline_relay",
	"foundry_blackout", "helix_containment", "transit_lockdown", "district_standoff"
]
const CITY_MISSION_TITLES: Array[String] = ["CIVIC DISTRESS", "ROOFTOP RESPONSE", "INDUSTRIAL RESCUE"]
const CAMPAIGN_PERSISTENCE_QA_SLOT := "qa_campaign_persistence"

signal cutscene_started(cutscene: Dictionary)
signal finale_unlocked
signal boss_phase_checkpointed(phase: int)
signal boss_defeated

const CHAPTERS: Array[Dictionary] = [
	{
		"id":"first_signal",
		"title":"THE FIRST SIGNAL",
		"subtitle":"ACT I  //  MERIDIAN DISTRICT",
		"required_progress":0,
		"lines":[
			"Dispatch: We have a new energy signature beneath the city grid.",
			"Field control: Start with the response beacons. Keep civilians clear.",
			"Your actions here will determine which operations become available."
		]
	},
	{
		"id":"fracture_line",
		"title":"FRACTURE LINE",
		"subtitle":"ACT II  //  THE NETWORK EXPANDS",
		"required_progress":2,
		"lines":[
			"Dispatch: The incidents are connected. Someone is testing the city's emergency network.",
			"Field control: We have traced the next signal beyond the original district.",
			"Secure the field contracts and prepare for a wider deployment."
		]
	},
	{
		"id":"silent_orbit",
		"title":"SILENT ORBIT",
		"subtitle":"ACT III  //  GLOBAL RESPONSE",
		"required_progress":4,
		"lines":[
			"Dispatch: A second pattern has appeared in the regional telemetry.",
			"Field control: This is no longer a local emergency. Use global travel to investigate.",
			"Complete another operation to reveal the final campaign briefing."
		]
	},
	{
		"id":"last_beacon",
		"title":"THE LAST BEACON",
		"subtitle":"ACT IV  //  CAMPAIGN FINALE",
		"required_progress":6,
		"lines":[
			"Dispatch: All response signals are converging on one source.",
			"Field control: This is the final operation in the current campaign arc.",
			"Campaign milestone reached. Further chapters can be added without changing the mission systems."
		]
	}
]

var _city: Node
var _side_missions: Node
var _city_events: Node
var _chapter_index := -1
var _last_progress := 0
var _pending_cutscene: Dictionary = {}
var _queued_cutscenes: Array[Dictionary] = []
var _visited_destinations: Array[String] = []
var _global_deployment_milestone_queued := false
var _finale_unlocked_emitted := false
var _boss_phase_checkpoint := 0
var _boss_defeated := false
var _save_persistence_enabled := true
var _last_persisted_activity_signature: Dictionary = {}

func configure(city: Node, side_missions: Node, city_events: Node = null) -> void:
	_city = city
	_side_missions = side_missions
	_city_events = city_events

static func sanitize_visited_destination_ids(values: Variant) -> Array[String]:
	var sanitized: Array[String] = []
	if typeof(values) != TYPE_ARRAY:
		return sanitized
	for value in values:
		var destination_id := str(value)
		if REGIONAL_DESTINATION_IDS.has(destination_id) and not sanitized.has(destination_id):
			sanitized.append(destination_id)
	return sanitized

func _ready() -> void:
	add_to_group("campaign_director")
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system != null and travel_system.has_signal("destination_arrived"):
		var arrival_callback := Callable(self, "_on_destination_arrived")
		if not travel_system.is_connected("destination_arrived", arrival_callback):
			travel_system.connect("destination_arrived", arrival_callback)
	var stored_profile: Dictionary = SaveManager.load_slot(CAMPAIGN_SAVE_SLOT)
	var stored_payload: Variant = stored_profile.get("payload", {})
	if stored_payload is Dictionary:
		var stored_campaign: Variant = stored_payload.get("campaign", {})
		if stored_campaign is Dictionary and not stored_campaign.is_empty():
			load_save_data(stored_campaign)
	if _chapter_index < 0:
		_chapter_index = 0
		_last_progress = _get_total_progress()
		_queue_cutscene(_chapter_index)
		_persist_campaign()
	_last_persisted_activity_signature = _get_activity_signature()
	if OS.get_cmdline_user_args().has("--self-test"):
		_run_persistence_contract_self_test()

func _process(_delta: float) -> void:
	var previous_chapter_index := _chapter_index
	var previous_progress := _last_progress
	var progress := _get_total_progress()
	while _chapter_index + 1 < CHAPTERS.size():
		var next_chapter: Dictionary = CHAPTERS[_chapter_index + 1]
		if progress < int(next_chapter["required_progress"]):
			break
		_chapter_index += 1
		_queue_cutscene(_chapter_index)
	if _chapter_index >= CHAPTERS.size() - 1 and not _finale_unlocked_emitted and not _boss_defeated:
		_finale_unlocked_emitted = true
		finale_unlocked.emit()
	var progress_changed := progress != previous_progress
	_last_progress = progress
	var activity_signature := _get_activity_signature()
	var activity_changed := activity_signature != _last_persisted_activity_signature
	if _chapter_index != previous_chapter_index or progress_changed or activity_changed:
		_persist_campaign()

func _get_total_progress() -> int:
	var total := 0
	if _city != null and is_instance_valid(_city):
		total += maxi(0, int(_city.get("completed_missions")))
	if _side_missions != null and is_instance_valid(_side_missions):
		total += maxi(0, int(_side_missions.get("completed_count")))
	return total

func _queue_cutscene(index: int) -> void:
	if index < 0 or index >= CHAPTERS.size():
		return
	var chapter: Dictionary = CHAPTERS[index]
	_enqueue_cutscene({
		"id": str(chapter["id"]),
		"title": str(chapter["title"]),
		"subtitle": str(chapter["subtitle"]),
		"lines": chapter["lines"].duplicate()
	})

func _on_destination_arrived(destination: Dictionary) -> void:
	var destination_id := str(destination.get("id", ""))
	if not REGIONAL_DESTINATION_IDS.has(destination_id) or _visited_destinations.has(destination_id):
		return
	_visited_destinations.append(destination_id)
	var region_name := str(destination.get("name", destination_id.to_upper()))
	var country_name := str(destination.get("country", "REGIONAL RESPONSE"))
	var landmark_name := str(destination.get("landmark", "the local signal site"))
	var operation := str(destination.get("operation", "Secure the local response zone."))
	_enqueue_cutscene({
		"id": "arrival_" + destination_id,
		"title": "DEPLOYMENT: " + region_name.to_upper(),
		"subtitle": "INTERNATIONAL RESPONSE  //  " + country_name.to_upper(),
		"lines": [
			"Dispatch: We've entered the " + country_name + " response zone.",
			"Field intel: Hostile activity is converging on " + landmark_name + ".",
			"Operation: " + operation,
			"Control: Open the map, mark the local signal, and engage the threat."
		]
	})
	_check_global_deployment_milestone()
	_persist_campaign()

func _check_global_deployment_milestone() -> void:
	if _global_deployment_milestone_queued or _visited_destinations.size() < 2:
		return
	_global_deployment_milestone_queued = true
	_enqueue_cutscene({
		"id": "global_deployment_milestone",
		"title": "GLOBAL RESPONSE NETWORK",
		"subtitle": "CAMPAIGN MILESTONE  //  TWO REGIONS SECURED",
		"lines": [
			"Dispatch: Two international response zones are now active.",
			"Field control: Your travel network is expanding. Regional incidents will escalate.",
			"New operations will be staged around each destination's landmark."
		]
	})

func _enqueue_cutscene(cutscene: Dictionary) -> void:
	if cutscene.is_empty():
		return
	if _pending_cutscene.is_empty():
		_pending_cutscene = cutscene.duplicate(true)
		cutscene_started.emit(_pending_cutscene.duplicate(true))
	else:
		var cutscene_id := str(cutscene.get("id", ""))
		if str(_pending_cutscene.get("id", "")) == cutscene_id:
			return
		for queued in _queued_cutscenes:
			if str(queued.get("id", "")) == cutscene_id:
				return
		_queued_cutscenes.append(cutscene.duplicate(true))

func get_pending_cutscene() -> Dictionary:
	return _pending_cutscene.duplicate(true)

func acknowledge_cutscene() -> void:
	_pending_cutscene.clear()
	if not _queued_cutscenes.is_empty():
		_pending_cutscene = _queued_cutscenes.pop_front()
		cutscene_started.emit(_pending_cutscene.duplicate(true))
	_persist_campaign()

func is_finale_unlocked() -> bool:
	return _chapter_index >= CHAPTERS.size() - 1

func is_boss_defeated() -> bool:
	return _boss_defeated

func record_boss_phase_checkpoint(phase: int) -> void:
	var safe_phase := clampi(phase, 1, 3)
	if safe_phase <= _boss_phase_checkpoint or _boss_defeated:
		return
	_boss_phase_checkpoint = safe_phase
	boss_phase_checkpointed.emit(safe_phase)
	if safe_phase > 1:
		var phase_title := "ESCALATION" if safe_phase == 2 else "FINAL DESPERATION"
		_enqueue_cutscene({
			"id": "campaign_boss_phase_%d" % safe_phase,
			"title": "THREAT SHIFT: " + phase_title,
			"subtitle": "FINAL OPERATION  //  CHECKPOINT %d/3" % safe_phase,
			"lines": [
				"Dispatch: The hostile has changed its attack rhythm. Adapt before committing again.",
				"Field control: Your progress through this phase is secured. Keep pressure on the target.",
				"Tactical update: Watch the warning radius and respond to the new attack window."
			]
		})
	_persist_campaign()

func record_boss_defeated() -> void:
	if _boss_defeated:
		return
	_boss_defeated = true
	_enqueue_cutscene({
		"id": "campaign_boss_defeated",
		"title": "THE LAST BEACON: SECURED",
		"subtitle": "CAMPAIGN FINALE  //  MERIDIAN RESPONSE COMPLETE",
		"lines": [
			"Dispatch: The hostile signal has collapsed. All active response zones are stabilising.",
			"Field control: You held the line through every escalation. The campaign finale is complete.",
			"Operations: Remaining regional incidents can now be handled as ongoing world activities."
		]
	})
	_persist_campaign()

func get_campaign_status_text() -> String:
	if _chapter_index < 0 or _chapter_index >= CHAPTERS.size():
		return "CAMPAIGN // UNAVAILABLE"
	var chapter: Dictionary = CHAPTERS[_chapter_index]
	return "ARC %02d/%02d  %s  // OPERATIONS %d/6" % [
		_chapter_index + 1,
		CHAPTERS.size(),
		str(chapter["title"]),
		mini(_get_total_progress(), 6)
	]

func set_save_persistence_enabled(enabled: bool) -> void:
	_save_persistence_enabled = enabled
	if enabled:
		_last_persisted_activity_signature.clear()

func is_save_persistence_enabled() -> bool:
	return _save_persistence_enabled

func _persist_campaign() -> bool:
	if not _save_persistence_enabled:
		_last_persisted_activity_signature = _get_activity_signature()
		return true
	var result: Dictionary = SaveManager.save_slot(CAMPAIGN_SAVE_SLOT, {"campaign": get_save_data()})
	if not bool(result.get("success", false)):
		push_warning("Campaign checkpoint could not be saved: " + str(result.get("error", "unknown error")))
		return false
	_last_persisted_activity_signature = _get_activity_signature()
	return true

func get_save_data() -> Dictionary:
	return {
		"chapter_index": _chapter_index,
		"total_progress": _get_total_progress(),
		"visited_destinations": _visited_destinations.duplicate(),
		"global_deployment_milestone_queued": _global_deployment_milestone_queued,
		"finale_unlocked_emitted": _finale_unlocked_emitted,
		"boss_phase_checkpoint": _boss_phase_checkpoint,
		"boss_defeated": _boss_defeated,
		"pending_cutscene": _pending_cutscene.duplicate(true),
		"queued_cutscenes": _queued_cutscenes.duplicate(true),
		"city_progress": _capture_city_progress(),
		"side_mission_progress": _capture_side_mission_progress(),
		"city_event_progress": _capture_city_event_progress()
	}

func load_save_data(data: Dictionary) -> void:
	_chapter_index = clampi(int(data.get("chapter_index", _chapter_index)), 0, CHAPTERS.size() - 1)
	_last_progress = maxi(0, int(data.get("total_progress", _get_total_progress())))
	_visited_destinations = sanitize_visited_destination_ids(data.get("visited_destinations", []))
	_global_deployment_milestone_queued = bool(data.get("global_deployment_milestone_queued", _visited_destinations.size() >= 2))
	_finale_unlocked_emitted = bool(data.get("finale_unlocked_emitted", _chapter_index >= CHAPTERS.size() - 1))
	_boss_phase_checkpoint = clampi(int(data.get("boss_phase_checkpoint", 0)), 0, 3)
	_boss_defeated = bool(data.get("boss_defeated", false))
	_pending_cutscene.clear()
	var saved_pending: Variant = data.get("pending_cutscene", {})
	if typeof(saved_pending) == TYPE_DICTIONARY and not saved_pending.is_empty():
		_pending_cutscene = saved_pending.duplicate(true)
	_queued_cutscenes.clear()
	var saved_queue: Variant = data.get("queued_cutscenes", [])
	if typeof(saved_queue) == TYPE_ARRAY:
		for value in saved_queue:
			if typeof(value) == TYPE_DICTIONARY and not value.is_empty():
				_queued_cutscenes.append(value.duplicate(true))
	var saved_city_progress: Variant = data.get("city_progress", {})
	if typeof(saved_city_progress) == TYPE_DICTIONARY and not (saved_city_progress as Dictionary).is_empty():
		_restore_city_progress(saved_city_progress)
	var saved_side_progress: Variant = data.get("side_mission_progress", {})
	if typeof(saved_side_progress) == TYPE_DICTIONARY and not (saved_side_progress as Dictionary).is_empty():
		_restore_side_mission_progress(saved_side_progress)
	var saved_city_event_progress: Variant = data.get("city_event_progress", {})
	if _city_events != null and is_instance_valid(_city_events) and _city_events.has_method("load_save_data"):
		_city_events.call("load_save_data", saved_city_event_progress)
	_last_progress = _get_total_progress()
	_last_persisted_activity_signature = _get_activity_signature()

func _capture_city_progress() -> Dictionary:
	if _city == null or not is_instance_valid(_city):
		return {}
	var waypoint_value: Variant = _city.get("waypoint_position")
	var waypoint_position: Vector3 = waypoint_value if waypoint_value is Vector3 else Vector3.ZERO
	return {
		"credits": maxi(0, int(_city.get("credits"))),
		"completed_missions": maxi(0, int(_city.get("completed_missions"))),
		"mission_index": maxi(0, int(_city.get("mission_index"))),
		"discovered_landmarks": sanitize_discovered_landmarks(_city.get("discovered")),
		"active_mission": _serialize_active_city_mission(_city.get("active_mission")),
		"mission_phase": str(_city.get("mission_phase")),
		"waypoint_name": str(_city.get("waypoint_name")).left(80),
		"waypoint_position": [waypoint_position.x, waypoint_position.y, waypoint_position.z]
	}

func _capture_side_mission_progress() -> Dictionary:
	if _side_missions == null or not is_instance_valid(_side_missions) or not _side_missions.has_method("get_save_data"):
		return {}
	var saved: Variant = _side_missions.call("get_save_data")
	return saved.duplicate(true) if typeof(saved) == TYPE_DICTIONARY else {}

func _capture_city_event_progress() -> Dictionary:
	if _city_events == null or not is_instance_valid(_city_events) or not _city_events.has_method("get_save_data"):
		return {}
	var saved: Variant = _city_events.call("get_save_data")
	return saved.duplicate(true) if typeof(saved) == TYPE_DICTIONARY else {}

func notify_activity_changed() -> void:
	# Event transitions call this when a checkpoint must be written immediately.
	if not _persist_campaign():
		push_warning("City emergency event progress is not yet checkpointed.")

func _get_activity_signature() -> Dictionary:
	return {
		"city": _capture_city_progress(),
		"side_missions": _capture_side_mission_progress(),
		"city_events": _capture_city_event_progress()
	}

static func sanitize_discovered_landmarks(value: Variant) -> Dictionary:
	var sanitized: Dictionary = {}
	for landmark_id in DISCOVERED_LANDMARK_IDS:
		sanitized[landmark_id] = bool(value.get(landmark_id, false)) if typeof(value) == TYPE_DICTIONARY else false
	return sanitized

func _serialize_active_city_mission(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY or (value as Dictionary).is_empty():
		return {}
	var mission: Dictionary = value
	var title := str(mission.get("title", ""))
	var destination_value: Variant = mission.get("destination", null)
	if not CITY_MISSION_TITLES.has(title) or not destination_value is Vector3:
		return {}
	var destination: Vector3 = destination_value
	return {
		"title": title,
		"brief": str(mission.get("brief", "")).left(240),
		"reward": clampi(int(mission.get("reward", 0)), 0, 1000000),
		"destination": [destination.x, destination.y, destination.z]
	}

func _decode_saved_vector3(value: Variant) -> Variant:
	if typeof(value) != TYPE_ARRAY:
		return null
	var components: Array = value
	if components.size() != 3:
		return null
	var numbers: Array[float] = []
	for component in components:
		if typeof(component) != TYPE_FLOAT and typeof(component) != TYPE_INT:
			return null
		var number := float(component)
		if not is_finite(number) or absf(number) > 1000.0:
			return null
		numbers.append(number)
	return Vector3(numbers[0], numbers[1], numbers[2])

func _deserialize_active_city_mission(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	var saved: Dictionary = value
	var title := str(saved.get("title", ""))
	if not CITY_MISSION_TITLES.has(title):
		return {}
	var decoded_position: Variant = _decode_saved_vector3(saved.get("destination", []))
	if not decoded_position is Vector3:
		return {}
	return {
		"title": title,
		"brief": str(saved.get("brief", "")).left(240),
		"reward": clampi(int(saved.get("reward", 0)), 0, 1000000),
		"destination": decoded_position
	}

func _restore_city_progress(value: Variant) -> void:
	if _city == null or not is_instance_valid(_city) or typeof(value) != TYPE_DICTIONARY:
		return
	var saved: Dictionary = value
	_city.set("credits", clampi(int(saved.get("credits", 0)), 0, 1000000000))
	_city.set("completed_missions", clampi(int(saved.get("completed_missions", 0)), 0, 1000000))
	_city.set("mission_index", clampi(int(saved.get("mission_index", 0)), 0, 1000000))
	_city.set("discovered", sanitize_discovered_landmarks(saved.get("discovered_landmarks", {})))
	var active_mission := _deserialize_active_city_mission(saved.get("active_mission", {}))
	_city.set("active_mission", active_mission)
	var mission_phase := str(saved.get("mission_phase", "idle"))
	if not ["approach", "clear"].has(mission_phase) or active_mission.is_empty():
		mission_phase = "idle"
	_city.set("mission_phase", mission_phase)
	var hostiles_value: Variant = _city.get("mission_hostiles")
	if hostiles_value is Array:
		for hostile in hostiles_value:
			if hostile is Node and is_instance_valid(hostile) and not hostile.is_queued_for_deletion():
				hostile.queue_free()
		hostiles_value.clear()
	var waypoint_value: Variant = _decode_saved_vector3(saved.get("waypoint_position", []))
	var waypoint_position: Vector3 = waypoint_value if waypoint_value is Vector3 else Vector3.ZERO
	var waypoint_name := str(saved.get("waypoint_name", "")).left(80)
	if not active_mission.is_empty():
		var mission_title := str(active_mission.get("title", ""))
		if mission_phase == "clear":
			if _city.has_method("_spawn_mission_hostiles"):
				_city.call("_spawn_mission_hostiles", active_mission.get("destination", Vector3.ZERO))
				waypoint_name = "ELIMINATE: " + mission_title
				waypoint_position = active_mission.get("destination", Vector3.ZERO)
		else:
			waypoint_name = "FACILITY: " + mission_title
			waypoint_position = active_mission.get("destination", Vector3.ZERO)
	if _city.has_method("set_waypoint"):
		_city.call("set_waypoint", waypoint_name, waypoint_position)

func _restore_side_mission_progress(value: Variant) -> void:
	if _side_missions == null or not is_instance_valid(_side_missions) or not _side_missions.has_method("load_save_data") or typeof(value) != TYPE_DICTIONARY:
		return
	var saved: Dictionary = value
	var active_id := str(saved.get("active_contract_id", ""))
	if not SIDE_CONTRACT_IDS.has(active_id):
		active_id = ""
	var safe_state := {
		"contract_index": clampi(int(saved.get("contract_index", 0)), 0, 1000000),
		"completed_count": clampi(int(saved.get("completed_count", 0)), 0, 1000000),
		"active_contract_id": active_id,
		"encounter_active": bool(saved.get("encounter_active", false)) and not active_id.is_empty(),
		"wave_index": clampi(int(saved.get("wave_index", 0)), 0, 2)
	}
	_side_missions.call("load_save_data", safe_state)

func _run_persistence_contract_self_test() -> void:
	if _city == null or not is_instance_valid(_city) or _side_missions == null or not is_instance_valid(_side_missions):
		push_error("Campaign persistence QA could not resolve city and side-mission systems.")
		assert(false, "Campaign persistence QA dependencies are unavailable.")
		return
	var original_side: Dictionary = _capture_side_mission_progress()
	var original_city_event: Dictionary = _capture_city_event_progress()
	var original_city_mission: Dictionary = _serialize_active_city_mission(_city.get("active_mission"))
	if not original_city_mission.is_empty() or not str(original_side.get("active_contract_id", "")).is_empty() or not str(original_city_event.get("active_event_id", "")).is_empty():
		print("CAMPAIGN_PERSISTENCE_RESULT=SKIPPED_ACTIVE_OPERATION")
		return
	SaveManager.delete_slot(CAMPAIGN_PERSISTENCE_QA_SLOT)
	var original_state := get_save_data()
	var original_credits := int(_city.get("credits"))
	var original_completed := int(_city.get("completed_missions"))
	var original_index := int(_city.get("mission_index"))
	var original_discovered: Dictionary = sanitize_discovered_landmarks(_city.get("discovered"))
	var test_discovered := original_discovered.duplicate(true)
	test_discovered["civic_spire"] = not bool(test_discovered.get("civic_spire", false))
	_city.set("credits", original_credits + 137)
	_city.set("completed_missions", original_completed + 1)
	_city.set("mission_index", original_index + 1)
	_city.set("discovered", test_discovered)
	_city.set("active_mission", {
		"title": "CIVIC DISTRESS",
		"brief": "Campaign persistence QA recovery objective.",
		"reward": 250,
		"destination": Vector3(0.0, 0.0, -82.0)
	})
	_city.set("mission_phase", "approach")
	_side_missions.call("load_save_data", {
		"contract_index": int(original_side.get("contract_index", 0)) + 1,
		"completed_count": int(original_side.get("completed_count", 0)) + 1,
		"active_contract_id": "foundry_relay",
		"encounter_active": false,
		"wave_index": 1
	})
	var test_event_state := CityEmergencyDirector.sanitize_save_data({
		"event_index": 2,
		"completed_count": int(original_city_event.get("completed_count", 0)) + 1,
		"active_event_id": "civic_crossing_rescue",
		"stage": "rescue",
		"rescued_civilians": 1,
		"wave_index": -1
	})
	if _city_events != null and is_instance_valid(_city_events) and _city_events.has_method("load_save_data"):
		_city_events.call("load_save_data", test_event_state)
	var expected := get_save_data()
	var signature_changed := _get_activity_signature() != _last_persisted_activity_signature
	var write_result: Dictionary = SaveManager.save_slot(CAMPAIGN_PERSISTENCE_QA_SLOT, {"campaign": expected})
	var stored_profile: Dictionary = SaveManager.load_slot(CAMPAIGN_PERSISTENCE_QA_SLOT)
	var stored_payload: Variant = stored_profile.get("payload", {})
	var stored_campaign: Variant = stored_payload.get("campaign", {}) if typeof(stored_payload) == TYPE_DICTIONARY else {}
	var stored_city: Variant = stored_campaign.get("city_progress", {}) if typeof(stored_campaign) == TYPE_DICTIONARY else {}
	var stored_side: Variant = stored_campaign.get("side_mission_progress", {}) if typeof(stored_campaign) == TYPE_DICTIONARY else {}
	var stored_city_event: Variant = stored_campaign.get("city_event_progress", {}) if typeof(stored_campaign) == TYPE_DICTIONARY else {}
	var snapshot_valid := bool(write_result.get("success", false)) and stored_campaign is Dictionary
	snapshot_valid = snapshot_valid and int(stored_city.get("credits", -1)) == original_credits + 137
	snapshot_valid = snapshot_valid and str(stored_city.get("mission_phase", "")) == "approach"
	snapshot_valid = snapshot_valid and bool(stored_city.get("discovered_landmarks", {}).get("civic_spire", false)) == bool(test_discovered["civic_spire"])
	snapshot_valid = snapshot_valid and str(stored_side.get("active_contract_id", "")) == "foundry_relay" and int(stored_side.get("wave_index", -1)) == 1
	snapshot_valid = snapshot_valid and str(stored_city_event.get("active_event_id", "")) == "civic_crossing_rescue"
	snapshot_valid = snapshot_valid and str(stored_city_event.get("stage", "")) == "rescue"
	snapshot_valid = snapshot_valid and int(stored_city_event.get("rescued_civilians", -1)) == 1
	var restored_valid := false
	if snapshot_valid:
		load_save_data(stored_campaign)
		var restored_city: Dictionary = _serialize_active_city_mission(_city.get("active_mission"))
		var restored_side_state: Dictionary = _capture_side_mission_progress()
		restored_valid = int(_city.get("credits")) == original_credits + 137
		restored_valid = restored_valid and int(_city.get("completed_missions")) == original_completed + 1
		restored_valid = restored_valid and int(_city.get("mission_index")) == original_index + 1
		restored_valid = restored_valid and str(_city.get("mission_phase")) == "approach"
		restored_valid = restored_valid and str(restored_city.get("title", "")) == "CIVIC DISTRESS"
		restored_valid = restored_valid and bool((_city.get("discovered") as Dictionary).get("civic_spire", false)) == bool(test_discovered["civic_spire"])
		restored_valid = restored_valid and str(restored_side_state.get("active_contract_id", "")) == "foundry_relay"
		restored_valid = restored_valid and int(restored_side_state.get("wave_index", -1)) == 1
		var restored_city_event: Dictionary = _capture_city_event_progress()
		restored_valid = restored_valid and str(restored_city_event.get("active_event_id", "")) == "civic_crossing_rescue"
		restored_valid = restored_valid and str(restored_city_event.get("stage", "")) == "rescue"
		restored_valid = restored_valid and int(restored_city_event.get("rescued_civilians", -1)) == 1
	load_save_data(original_state)
	_last_progress = _get_total_progress()
	_last_persisted_activity_signature = _get_activity_signature()
	SaveManager.delete_slot(CAMPAIGN_PERSISTENCE_QA_SLOT)
	var checks := [
		{"name": "activity_signature_tracks_world_and_contract_changes", "passed": signature_changed},
		{"name": "campaign_snapshot_serializes_city_and_side_contracts", "passed": snapshot_valid},
		{"name": "campaign_snapshot_restores_mission_rewards_discovery_and_active_ops", "passed": restored_valid},
		{"name": "city_event_snapshot_serializes_and_restores_rescue_stage", "passed": snapshot_valid and restored_valid}
	]
	var passed := true
	for check in checks:
		var check_passed := bool(check.get("passed", false))
		passed = passed and check_passed
		print("CAMPAIGN_PERSISTENCE_CHECK=%s|%s" % [str(check.get("name", "UNKNOWN")), "PASS" if check_passed else "FAIL"])
	print("CAMPAIGN_PERSISTENCE_RESULT=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	assert(passed, "Campaign progression persistence QA failed.")
