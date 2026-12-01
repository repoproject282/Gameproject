extends Node
## Progression director for the original Meridian campaign and regional story briefings.

const SaveManager = preload("res://scripts/save_manager.gd")
const CAMPAIGN_SAVE_SLOT := "campaign"
const REGIONAL_DESTINATION_IDS: Array[String] = [
	"new_york", "london", "tokyo", "paris", "sydney"
]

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

func configure(city: Node, side_missions: Node) -> void:
	_city = city
	_side_missions = side_missions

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

func _process(_delta: float) -> void:
	var previous_chapter_index := _chapter_index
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
	_last_progress = progress
	if _chapter_index != previous_chapter_index:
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

func is_save_persistence_enabled() -> bool:
	return _save_persistence_enabled

func _persist_campaign() -> bool:
	if not _save_persistence_enabled:
		return true
	var result: Dictionary = SaveManager.save_slot(CAMPAIGN_SAVE_SLOT, {"campaign": get_save_data()})
	if not bool(result.get("success", false)):
		push_warning("Campaign checkpoint could not be saved: " + str(result.get("error", "unknown error")))
		return false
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
		"queued_cutscenes": _queued_cutscenes.duplicate(true)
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
