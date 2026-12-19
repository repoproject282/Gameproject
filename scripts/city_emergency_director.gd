extends Node3D
## Repeatable city emergency events: rescue civilians, then clear escalating hostile waves.
## Event state is serialized by CampaignDirector; encounter enemies remain normal production combatants.

const MissionEnemy = preload("res://scripts/training_target.gd")
const VALID_ENEMY_ARCHETYPES: Array[String] = ["striker", "bruiser", "aerial"]
const CIVILIAN_COUNT := 2
const CIVILIAN_OFFSETS: Array[Vector3] = [
	Vector3(-3.2, 0.0, 1.8),
	Vector3(3.2, 0.0, -1.8)
]
const ENEMY_OFFSETS: Array[Vector3] = [
	Vector3(-6.0, 0.0, -4.0),
	Vector3(6.0, 0.0, -4.0),
	Vector3(0.0, 0.0, -7.0)
]
const EVENTS: Array[Dictionary] = [
	{
		"id": "civic_crossing_rescue",
		"title": "CIVIC CROSSING RESCUE",
		"position": Vector3(24.0, 0.0, 16.0),
		"reward": 180,
		"waves": [["striker", "striker"], ["bruiser", "striker"], ["aerial", "bruiser"]]
	},
	{
		"id": "foundry_evacuation",
		"title": "FOUNDRY EVACUATION",
		"position": Vector3(-28.0, 0.0, 26.0),
		"reward": 220,
		"waves": [["striker", "bruiser"], ["aerial", "striker"], ["bruiser", "aerial"]]
	},
	{
		"id": "eastline_shelter",
		"title": "EASTLINE SHELTER",
		"position": Vector3(28.0, 0.0, -28.0),
		"reward": 250,
		"waves": [["aerial", "striker"], ["bruiser", "bruiser"], ["aerial", "bruiser"]]
	}
]

var _city: Node3D
var _active_event: Dictionary = {}
var _event_index := 0
var _stage := "idle"
var _rescued_civilians := 0
var _wave_index := -1
var _civilians: Array[Node3D] = []
var _enemies: Array[CharacterBody3D] = []
var _beacons: Array[Node3D] = []
var _last_city_visible := true
var completed_count := 0

func configure(city: Node3D) -> void:
	_city = city

func _ready() -> void:
	add_to_group("city_emergency_director")
	if _city == null:
		_city = get_parent() as Node3D
	if _city == null:
		push_error("CityEmergencyDirector requires MeridianDistrict as its city parent.")
		return
	_build_event_beacons()
	_run_contract_checks()
	_last_city_visible = _city.visible
	print("CITY_EMERGENCY_NETWORK=READY|EVENTS=%d|CIVILIANS_PER_EVENT=%d|WAVES_PER_EVENT=3" % [
		EVENTS.size(), CIVILIAN_COUNT
	])
	if OS.get_cmdline_user_args().has("--self-test"):
		call_deferred("_run_lifecycle_contract_self_test")

func _process(_delta: float) -> void:
	if _city == null or not is_instance_valid(_city):
		return
	var city_visible := _city.visible
	if city_visible != _last_city_visible:
		_apply_city_visibility(city_visible)
		_last_city_visible = city_visible
	if not city_visible:
		return
	if _stage == "waves" and _remaining_enemies() == 0:
		_advance_wave_or_complete()

func _apply_city_visibility(city_visible: bool) -> void:
	for civilian in _civilians:
		if not is_instance_valid(civilian) or civilian.is_queued_for_deletion():
			continue
		var rescue_area := civilian.get_node_or_null("RescueArea") as Area3D
		if rescue_area != null:
			rescue_area.monitoring = city_visible
	for enemy in _enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		enemy.set_process(city_visible)
		enemy.set_physics_process(city_visible)
	for beacon in _beacons:
		if is_instance_valid(beacon):
			beacon.visible = city_visible

func _build_event_beacons() -> void:
	var beacon_colors: Array[Color] = [
		Color(0.12, 0.86, 1.0),
		Color(1.0, 0.48, 0.14),
		Color(0.28, 0.92, 0.64)
	]
	for index in range(EVENTS.size()):
		var event: Dictionary = EVENTS[index]
		var root := Node3D.new()
		root.name = "CityEmergencyBeacon_" + str(event["id"])
		root.position = event["position"]
		add_child(root)
		var color: Color = beacon_colors[index % beacon_colors.size()]
		var material := StandardMaterial3D.new()
		material.albedo_color = color.darkened(0.28)
		material.metallic = 0.38
		material.roughness = 0.34
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.25
		var mast := MeshInstance3D.new()
		mast.name = "EmergencyBeaconMast"
		var mast_mesh := CylinderMesh.new()
		mast_mesh.top_radius = 0.12
		mast_mesh.bottom_radius = 0.24
		mast_mesh.height = 2.0
		mast.mesh = mast_mesh
		mast.position.y = 1.0
		mast.material_override = material
		root.add_child(mast)
		var crown := MeshInstance3D.new()
		crown.name = "EmergencyBeaconCrown"
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 0.34
		crown_mesh.height = 0.68
		crown_mesh.radial_segments = 12
		crown.mesh = crown_mesh
		crown.position.y = 2.05
		crown.material_override = material
		root.add_child(crown)
		var ring := MeshInstance3D.new()
		ring.name = "EmergencyBeaconGroundRing"
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.62
		ring_mesh.outer_radius = 0.76
		ring.mesh = ring_mesh
		ring.rotation_degrees.x = 90.0
		ring.position.y = 0.09
		ring.material_override = material
		root.add_child(ring)
		var label := Label3D.new()
		label.name = "EmergencyBeaconLabel"
		label.text = "CITY RESPONSE"
		label.position.y = 2.7
		label.font_size = 30
		label.pixel_size = 0.012
		label.outline_size = 8
		label.modulate = color
		root.add_child(label)
		_beacons.append(root)

func accept_next_event() -> bool:
	if not can_accept() or EVENTS.is_empty():
		return false
	var event_position := posmod(_event_index, EVENTS.size())
	_active_event = EVENTS[event_position].duplicate(true)
	_event_index += 1
	_stage = "rescue"
	_rescued_civilians = 0
	_wave_index = -1
	_spawn_remaining_civilians()
	_set_event_waypoint("RESCUE CIVILIANS: " + str(_active_event.get("title", "CITY RESPONSE")))
	print("CITY_EMERGENCY_STARTED=%s|CIVILIANS=%d|WAVES=3" % [
		str(_active_event.get("id", "")), CIVILIAN_COUNT
	])
	return true

func can_accept() -> bool:
	if not _active_event.is_empty() or _city == null or not is_instance_valid(_city) or not _city.visible:
		return false
	return not _has_competing_operation()

func _has_competing_operation() -> bool:
	if _city != null and is_instance_valid(_city):
		var active_mission: Variant = _city.get("active_mission")
		if typeof(active_mission) == TYPE_DICTIONARY and not (active_mission as Dictionary).is_empty():
			return true
	var side_system := get_tree().get_first_node_in_group("side_mission_spawner")
	if side_system != null and side_system.has_method("get_active_status_text"):
		return not str(side_system.call("get_active_status_text")).is_empty()
	return false

func get_action_label() -> String:
	if _city == null or not is_instance_valid(_city) or not _city.visible:
		return "RETURN TO MERIDIAN"
	if not _active_event.is_empty():
		return "CITY RESPONSE ACTIVE"
	if _has_competing_operation():
		return "FINISH ACTIVE OPERATION"
	return "START CITY RESPONSE"

func get_active_event_id() -> String:
	return str(_active_event.get("id", ""))

func get_status_text() -> String:
	if _active_event.is_empty():
		return "CITY RESPONSE NETWORK READY  //  COMPLETED %d" % completed_count
	var title := str(_active_event.get("title", "CITY RESPONSE"))
	if _stage == "rescue":
		return "%s  //  RESCUE %d/%d CIVILIANS" % [title, _rescued_civilians, CIVILIAN_COUNT]
	var waves: Array = _active_event.get("waves", [])
	return "%s  //  HOSTILE WAVE %d/%d  //  %d REMAINING" % [
		title, _wave_index + 1, waves.size(), _remaining_enemies()
	]

func _spawn_remaining_civilians() -> void:
	_clear_civilians()
	for index in range(_rescued_civilians, CIVILIAN_COUNT):
		var citizen := Node3D.new()
		citizen.name = "RescueCivilian_%02d" % index
		citizen.position = _active_event.get("position", Vector3.ZERO) + CIVILIAN_OFFSETS[index]
		add_child(citizen)
		var accent := Color(0.16, 0.72, 0.88) if index == 0 else Color(0.90, 0.56, 0.20)
		var torso_material := StandardMaterial3D.new()
		torso_material.albedo_color = accent.darkened(0.20)
		torso_material.roughness = 0.72
		var head_material := StandardMaterial3D.new()
		head_material.albedo_color = Color(0.78, 0.60, 0.46)
		head_material.roughness = 0.88
		var torso := MeshInstance3D.new()
		torso.name = "CivilianTorso"
		var torso_mesh := CapsuleMesh.new()
		torso_mesh.radius = 0.24
		torso_mesh.height = 0.94
		torso_mesh.radial_segments = 10
		torso.mesh = torso_mesh
		torso.position.y = 0.78
		torso.material_override = torso_material
		citizen.add_child(torso)
		var vest := MeshInstance3D.new()
		vest.name = "CivilianRescueVest"
		var vest_mesh := BoxMesh.new()
		vest_mesh.size = Vector3(0.40, 0.42, 0.27)
		vest.mesh = vest_mesh
		vest.position = Vector3(0.0, 0.82, -0.035)
		vest.material_override = torso_material
		citizen.add_child(vest)
		var head := MeshInstance3D.new()
		head.name = "CivilianHead"
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.17
		head_mesh.height = 0.34
		head_mesh.radial_segments = 10
		head.mesh = head_mesh
		head.position = Vector3(0.0, 1.43, 0.0)
		head.material_override = head_material
		citizen.add_child(head)
		var marker := MeshInstance3D.new()
		marker.name = "CivilianRescueMarker"
		var marker_mesh := TorusMesh.new()
		marker_mesh.inner_radius = 0.46
		marker_mesh.outer_radius = 0.55
		marker.mesh = marker_mesh
		marker.rotation_degrees.x = 90.0
		marker.position.y = 0.10
		marker.material_override = _make_emissive_material(accent, 1.4)
		citizen.add_child(marker)
		var rescue_area := Area3D.new()
		rescue_area.name = "RescueArea"
		rescue_area.collision_layer = 0
		rescue_area.collision_mask = 1
		rescue_area.monitoring = _city.visible
		rescue_area.monitorable = false
		rescue_area.position.y = 0.9
		var rescue_shape := CollisionShape3D.new()
		var rescue_sphere := SphereShape3D.new()
		rescue_sphere.radius = 2.25
		rescue_shape.shape = rescue_sphere
		rescue_area.add_child(rescue_shape)
		rescue_area.body_entered.connect(_on_civilian_body_entered.bind(citizen))
		citizen.add_child(rescue_area)
		_civilians.append(citizen)

func _on_civilian_body_entered(body: Node3D, citizen: Node3D) -> void:
	if body == null or not is_instance_valid(body) or not body.is_in_group("player"):
		return
	if _stage != "rescue" or citizen == null or not is_instance_valid(citizen) or not _civilians.has(citizen):
		return
	var rescue_area := citizen.get_node_or_null("RescueArea") as Area3D
	if rescue_area != null:
		rescue_area.monitoring = false
	_civilians.erase(citizen)
	citizen.queue_free()
	_rescued_civilians = mini(_rescued_civilians + 1, CIVILIAN_COUNT)
	print("CITY_CIVILIAN_RESCUED=%d/%d" % [_rescued_civilians, CIVILIAN_COUNT])
	if _rescued_civilians >= CIVILIAN_COUNT:
		_stage = "waves"
		_wave_index = 0
		_spawn_wave()
	_set_event_waypoint("DEFEND CIVILIANS: " + str(_active_event.get("title", "CITY RESPONSE")))
	_notify_event_progress()

func _spawn_wave() -> void:
	_clear_enemies()
	if _active_event.is_empty() or _stage != "waves":
		return
	var waves_value: Variant = _active_event.get("waves", [])
	if not waves_value is Array:
		return
	var waves: Array = waves_value
	if _wave_index < 0 or _wave_index >= waves.size():
		return
	var enemy_types_value: Variant = waves[_wave_index]
	if not enemy_types_value is Array:
		return
	var enemy_types: Array = enemy_types_value
	var origin_value: Variant = _active_event.get("position", Vector3.ZERO)
	var origin: Vector3 = origin_value if origin_value is Vector3 else Vector3.ZERO
	for index in range(enemy_types.size()):
		var enemy := MissionEnemy.new() as CharacterBody3D
		if enemy == null:
			continue
		var archetype := str(enemy_types[index])
		if not VALID_ENEMY_ARCHETYPES.has(archetype):
			enemy.free()
			continue
		enemy.call("configure_archetype", archetype)
		enemy.set("defeated_removes_target", true)
		enemy.name = "CityEmergencyHostile_W%d_%d" % [_wave_index + 1, index]
		add_child(enemy)
		enemy.global_position = to_global(origin + ENEMY_OFFSETS[index % ENEMY_OFFSETS.size()])
		_enemies.append(enemy)
	print("CITY_EMERGENCY_WAVE_STARTED=%d/3|ENEMIES=%d" % [_wave_index + 1, _enemies.size()])
	_notify_event_progress()

func _remaining_enemies() -> int:
	var remaining := 0
	for enemy in _enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			remaining += 1
	return remaining

func _advance_wave_or_complete() -> void:
	if _active_event.is_empty() or _stage != "waves":
		return
	var waves: Array = _active_event.get("waves", [])
	if _wave_index + 1 < waves.size():
		_wave_index += 1
		_spawn_wave()
		_set_event_waypoint("DEFEND CIVILIANS: WAVE %d/3" % [_wave_index + 1])
		return
	_complete_active_event()

func _complete_active_event() -> void:
	if _active_event.is_empty():
		return
	var title := str(_active_event.get("title", "CITY RESPONSE"))
	var reward := clampi(int(_active_event.get("reward", 0)), 0, 1000000)
	if _city != null and is_instance_valid(_city):
		_city.set("credits", maxi(0, int(_city.get("credits")) + reward))
		_city.set("completed_missions", maxi(0, int(_city.get("completed_missions")) + 1))
	_clear_enemies()
	_clear_civilians()
	_active_event.clear()
	_stage = "idle"
	_rescued_civilians = 0
	_wave_index = -1
	completed_count += 1
	_clear_event_waypoint()
	print("CITY_EMERGENCY_COMPLETED=%s|REWARD=%d|COMPLETED=%d" % [title, reward, completed_count])
	_notify_event_progress()

func _clear_civilians() -> void:
	for citizen in _civilians:
		if is_instance_valid(citizen) and not citizen.is_queued_for_deletion():
			citizen.queue_free()
	_civilians.clear()

func _clear_enemies() -> void:
	for enemy in _enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			enemy.queue_free()
	_enemies.clear()

func _set_event_waypoint(label: String) -> void:
	if _city != null and is_instance_valid(_city) and _city.has_method("set_waypoint"):
		_city.call("set_waypoint", "CITY RESPONSE: " + label, _active_event.get("position", Vector3.ZERO))

func _clear_event_waypoint() -> void:
	if _city == null or not is_instance_valid(_city):
		return
	if str(_city.get("waypoint_name")).begins_with("CITY RESPONSE:") and _city.has_method("set_waypoint"):
		_city.call("set_waypoint", "", Vector3.ZERO)

func _notify_event_progress() -> void:
	# CampaignDirector observes the activity signature every frame and checkpoints changed state.
	var campaign := get_tree().get_first_node_in_group("campaign_director")
	if campaign != null and campaign.has_method("notify_activity_changed"):
		campaign.call("notify_activity_changed")

func get_save_data() -> Dictionary:
	return {
		"event_index": clampi(_event_index, 0, 1000000),
		"completed_count": clampi(completed_count, 0, 1000000),
		"active_event_id": str(_active_event.get("id", "")),
		"stage": _stage if _stage in ["rescue", "waves"] else "idle",
		"rescued_civilians": clampi(_rescued_civilians, 0, CIVILIAN_COUNT),
		"wave_index": _wave_index
	}

func load_save_data(value: Variant) -> void:
	var safe := sanitize_save_data(value)
	_clear_civilians()
	_clear_enemies()
	_event_index = int(safe.get("event_index", 0))
	completed_count = int(safe.get("completed_count", 0))
	_active_event.clear()
	_stage = "idle"
	_rescued_civilians = 0
	_wave_index = -1
	var event_id := str(safe.get("active_event_id", ""))
	if event_id.is_empty():
		_clear_event_waypoint()
		return
	for event_value in EVENTS:
		if str(event_value.get("id", "")) == event_id:
			_active_event = event_value.duplicate(true)
			break
	if _active_event.is_empty():
		return
	_stage = str(safe.get("stage", "idle"))
	_rescued_civilians = int(safe.get("rescued_civilians", 0))
	_wave_index = int(safe.get("wave_index", -1))
	if _stage == "rescue":
		_spawn_remaining_civilians()
		_set_event_waypoint("RESCUE CIVILIANS: " + str(_active_event.get("title", "CITY RESPONSE")))
	elif _stage == "waves":
		_rescued_civilians = CIVILIAN_COUNT
		_spawn_wave()
		_set_event_waypoint("DEFEND CIVILIANS: WAVE %d/3" % [_wave_index + 1])
	else:
		_active_event.clear()
		_stage = "idle"
		_rescued_civilians = 0
		_wave_index = -1

static func sanitize_save_data(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {
			"event_index": 0, "completed_count": 0, "active_event_id": "",
			"stage": "idle", "rescued_civilians": 0, "wave_index": -1
		}
	var saved: Dictionary = value
	var event_id := str(saved.get("active_event_id", ""))
	var valid_event := false
	for event in EVENTS:
		if str(event.get("id", "")) == event_id:
			valid_event = true
			break
	if not valid_event:
		event_id = ""
	var stage := str(saved.get("stage", "idle"))
	if not ["rescue", "waves"].has(stage) or event_id.is_empty():
		stage = "idle"
	return {
		"event_index": clampi(int(saved.get("event_index", 0)), 0, 1000000),
		"completed_count": clampi(int(saved.get("completed_count", 0)), 0, 1000000),
		"active_event_id": event_id,
		"stage": stage,
		"rescued_civilians": clampi(int(saved.get("rescued_civilians", 0)), 0, CIVILIAN_COUNT) if stage == "rescue" else (CIVILIAN_COUNT if stage == "waves" else 0),
		"wave_index": clampi(int(saved.get("wave_index", 0)), 0, 2) if stage == "waves" else -1
	}

static func validate_event_catalog() -> bool:
	var seen: Dictionary = {}
	for event_value in EVENTS:
		if typeof(event_value) != TYPE_DICTIONARY:
			return false
		var event: Dictionary = event_value
		var event_id := str(event.get("id", ""))
		if event_id.is_empty() or seen.has(event_id):
			return false
		seen[event_id] = true
		var position_value: Variant = event.get("position", null)
		if not position_value is Vector3:
			return false
		var position: Vector3 = position_value
		if absf(position.x) > 80.0 or absf(position.z) > 80.0:
			return false
		if int(event.get("reward", 0)) <= 0:
			return false
		var waves_value: Variant = event.get("waves", null)
		if not waves_value is Array or (waves_value as Array).size() != 3:
			return false
		for wave_value in waves_value:
			if not wave_value is Array or (wave_value as Array).is_empty():
				return false
			for archetype_value in wave_value:
				if not VALID_ENEMY_ARCHETYPES.has(str(archetype_value)):
					return false
	return seen.size() == EVENTS.size()

func _run_contract_checks() -> void:
	var valid_state := sanitize_save_data({
		"event_index": 2, "completed_count": 4, "active_event_id": "civic_crossing_rescue",
		"stage": "rescue", "rescued_civilians": 1, "wave_index": 9
	})
	var invalid_state := sanitize_save_data({
		"event_index": -10, "completed_count": 999999999, "active_event_id": "not_a_city_event",
		"stage": "waves", "rescued_civilians": 99, "wave_index": 99
	})
	var checks: Array[bool] = [
		validate_event_catalog(),
		EVENTS.size() == 3,
		VALID_ENEMY_ARCHETYPES.size() == 3,
		valid_state.get("active_event_id") == "civic_crossing_rescue",
		valid_state.get("stage") == "rescue",
		int(valid_state.get("rescued_civilians", -1)) == 1,
		int(invalid_state.get("event_index", -1)) == 0,
		int(invalid_state.get("completed_count", 1000001)) == 1000000,
		str(invalid_state.get("active_event_id", "x")).is_empty(),
		str(invalid_state.get("stage", "x")) == "idle"
	]
	var passed := true
	for check in checks:
		passed = passed and check
	print("CITY_EMERGENCY_CONTRACT=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	if not passed:
		push_error("City emergency event catalog or save lifecycle contract failed.")
	assert(passed, "City emergency event contract failed.")

func _run_lifecycle_contract_self_test() -> void:
	# This diagnostic runs only under --self-test and restores all live state before returning.
	if _city == null or not is_instance_valid(_city):
		set_meta("city_emergency_lifecycle_complete", true)
		set_meta("city_emergency_lifecycle_passed", false)
		_register_lifecycle_result(false, "City reference unavailable")
		push_error("City emergency lifecycle QA has no city reference.")
		return
	if not can_accept():
		set_meta("city_emergency_lifecycle_complete", true)
		set_meta("city_emergency_lifecycle_passed", false)
		_register_lifecycle_result(false, "Skipped because another operation is active or Meridian is hidden")
		print("CITY_EMERGENCY_LIFECYCLE_RESULT=SKIPPED_ACTIVE_OPERATION")
		return

	var original_event_state := get_save_data()
	var original_credits := int(_city.get("credits"))
	var original_completed_missions := int(_city.get("completed_missions"))
	var original_waypoint_name := str(_city.get("waypoint_name"))
	var original_waypoint_position_value: Variant = _city.get("waypoint_position")
	var original_waypoint_position: Vector3 = original_waypoint_position_value if original_waypoint_position_value is Vector3 else Vector3.ZERO
	var campaign := get_tree().get_first_node_in_group("campaign_director")
	var campaign_persistence_was_enabled := true
	if campaign != null and campaign.has_method("is_save_persistence_enabled"):
		campaign_persistence_was_enabled = bool(campaign.call("is_save_persistence_enabled"))
	if campaign != null and campaign.has_method("set_save_persistence_enabled"):
		campaign.call("set_save_persistence_enabled", false)

	var expected_event_position := posmod(_event_index, EVENTS.size())
	var expected_reward := int(EVENTS[expected_event_position].get("reward", 0))
	var expected_completed := completed_count + 1
	var expected_city_missions := original_completed_missions + 1
	var checks: Array[Dictionary] = []

	var rescuer_probe := Node3D.new()
	rescuer_probe.name = "CityEmergencyLifecycleRescuerProbe"
	rescuer_probe.add_to_group("player")
	get_tree().root.add_child(rescuer_probe)

	var accepted := accept_next_event()
	checks.append({"name": "event_acceptance_spawns_rescue_stage", "passed": accepted and _stage == "rescue" and _civilians.size() == CIVILIAN_COUNT})

	var signal_routes_valid := accepted
	if accepted:
		var civilian_snapshot: Array[Node3D] = []
		for civilian in _civilians:
			civilian_snapshot.append(civilian)
		for civilian in civilian_snapshot:
			if not is_instance_valid(civilian):
				signal_routes_valid = false
				continue
			var rescue_area := civilian.get_node_or_null("RescueArea") as Area3D
			if rescue_area == null or not rescue_area.body_entered.is_connected(Callable(self, "_on_civilian_body_entered").bind(civilian)):
				signal_routes_valid = false
				continue
			# Emit the same signal and bound callback used by the live Area3D physics trigger.
			rescue_area.body_entered.emit(rescuer_probe)
	checks.append({"name": "civilian_rescue_area_signals_advance_to_wave_one", "passed": signal_routes_valid and _rescued_civilians == CIVILIAN_COUNT and _civilians.is_empty() and _stage == "waves" and _wave_index == 0})
	checks.append({"name": "wave_one_spawns_two_live_production_enemies", "passed": _stage == "waves" and _wave_index == 0 and _remaining_enemies() == 2})

	var all_waves_advanced := accepted and _stage == "waves" and _wave_index == 0
	for wave_index in range(3):
		var enemy_snapshot: Array[CharacterBody3D] = []
		for enemy in _enemies:
			enemy_snapshot.append(enemy)
		for enemy in enemy_snapshot:
			if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.has_method("take_damage"):
				all_waves_advanced = false
				continue
			# Exceed worst-case standard-enemy super-armour reduction (72% applied damage).
			var defeat_damage := maxf(1.0, float(enemy.get("health")) * 2.0 + 1.0)
			enemy.call("take_damage", defeat_damage, Vector3.ZERO)
		if _remaining_enemies() != 0:
			all_waves_advanced = false
			break
		_advance_wave_or_complete()
		if wave_index < 2:
			if _stage != "waves" or _wave_index != wave_index + 1 or _remaining_enemies() != 2:
				all_waves_advanced = false
		else:
			if not _active_event.is_empty() or _stage != "idle":
				all_waves_advanced = false
	checks.append({"name": "production_damage_defeats_all_three_escalating_waves", "passed": all_waves_advanced})

	checks.append({"name": "event_completion_awards_credits_and_mission_progress", "passed": int(_city.get("credits")) == original_credits + expected_reward and int(_city.get("completed_missions")) == expected_city_missions and completed_count == expected_completed})

	# Remove every temporary actor and restore the pre-test event, city and campaign state.
	_clear_civilians()
	_clear_enemies()
	if is_instance_valid(rescuer_probe) and not rescuer_probe.is_queued_for_deletion():
		rescuer_probe.queue_free()
	load_save_data(original_event_state)
	_city.set("credits", original_credits)
	_city.set("completed_missions", original_completed_missions)
	if _city.has_method("set_waypoint"):
		_city.call("set_waypoint", original_waypoint_name, original_waypoint_position)
	if campaign != null and is_instance_valid(campaign) and campaign.has_method("set_save_persistence_enabled"):
		campaign.call("set_save_persistence_enabled", campaign_persistence_was_enabled)

	var passed := true
	for check in checks:
		var check_passed := bool(check.get("passed", false))
		passed = passed and check_passed
		print("CITY_EMERGENCY_LIFECYCLE_CHECK=%s|%s" % [
			str(check.get("name", "UNKNOWN")), "PASS" if check_passed else "FAIL"
		])
	print("CITY_EMERGENCY_LIFECYCLE_RESULT=%s|CHECKS=%d" % [
		"PASS" if passed else "FAIL", checks.size()
	])
	set_meta("city_emergency_lifecycle_passed", passed)
	set_meta("city_emergency_lifecycle_complete", true)
	_register_lifecycle_result(passed, "%d event lifecycle assertions completed" % checks.size())
	if not passed:
		push_error("City emergency event lifecycle QA failed.")

func _register_lifecycle_result(passed: bool, detail: String) -> void:
	# CityEmergencyDirector is added before main.gd attaches InGameSelfTest.
	# Defer registration until the main scene's _ready() has finished wiring QA.
	call_deferred("_register_lifecycle_result_after_scene_ready", passed, detail)

func _register_lifecycle_result_after_scene_ready(passed: bool, detail: String) -> void:
	var scene_root := get_tree().current_scene
	var test_runner := scene_root.get_node_or_null("InGameSelfTest") if scene_root != null else null
	if test_runner != null and test_runner.has_method("_check"):
		test_runner.call("_check", "city_emergency_event_lifecycle", passed, detail)
	else:
		push_error("City emergency lifecycle result could not be registered in the standard self-test report.")

func _make_emissive_material(color: Color, strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.12)
	material.roughness = 0.4
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = strength
	return material
