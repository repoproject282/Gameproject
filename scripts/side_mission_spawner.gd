extends Node3D
## Fixed-capacity side-contract markers that launch short combat encounters.

signal contract_completed(title: String, reward: int, total_completed: int)

const MissionEnemy = preload("res://scripts/training_target.gd")
const VALID_ENEMY_ARCHETYPES: Array[String] = ["striker", "aerial", "bruiser", "boss"]
const ENEMY_OFFSETS := [
	Vector3(-4.0, 0.05, -2.0),
	Vector3(4.0, 0.05, -2.0),
	Vector3(0.0, 0.05, -6.0)
]
const CONTRACTS: Array[Dictionary] = [
	{"id":"foundry_relay","title":"FOUNDRY RELAY","brief":"Reach the damaged relay beacon at Foundry Row, then clear three escalating response waves.","reward":180,"position":Vector3(-42.0, 0.0, 42.0),"enemies":["striker","striker","bruiser"],"waves":[["striker","striker"],["striker","bruiser"],["aerial"]]},
	{"id":"helix_courier","title":"HELIX COURIER","brief":"Recover the emergency capsule and survive three interception waves.","reward":220,"position":Vector3(42.0, 0.0, -42.0),"enemies":["aerial","striker","bruiser"],"waves":[["aerial","striker"],["bruiser","striker"],["aerial","aerial"]]},
	{"id":"station_rescue","title":"STATION RESCUE","brief":"Secure the stranded responders and defeat the final heavy assault leader.","reward":260,"position":Vector3(0.0, 0.0, -64.0),"enemies":["boss","striker","aerial"],"waves":[["striker","aerial"],["bruiser","aerial"],["boss"]]},
	{"id":"civic_evacuation","title":"CIVIC SPIRE EVACUATION","brief":"Escort the last response team out of Civic Spire and neutralise the aerial interception unit.","reward":210,"position":Vector3(-60.0, 0.0, -16.0),"enemies":["striker","aerial"],"waves":[["striker","aerial"],["bruiser","striker"],["aerial","boss"]]},
	{"id":"plaza_containment","title":"HELIX PLAZA CONTAINMENT","brief":"Contain a cascading power-grid incident before the plaza security perimeter collapses.","reward":235,"position":Vector3(60.0, 0.0, -16.0),"enemies":["striker","bruiser"],"waves":[["striker","striker"],["aerial","bruiser"],["bruiser","boss"]]},
	{"id":"metro_tunnel_sweep","title":"METRO TUNNEL SWEEP","brief":"Clear the transit approach and stop a coordinated ambush beneath Central Station.","reward":245,"position":Vector3(0.0, 0.0, 64.0),"enemies":["aerial","striker"],"waves":[["aerial","striker"],["aerial","aerial"],["bruiser"]]},
	{"id":"skyline_intercept","title":"SKYLINE INTERCEPT","brief":"Intercept a fast-moving hostile unit crossing the eastern skyline before it reaches the civic core.","reward":270,"position":Vector3(62.0, 0.0, 2.0),"enemies":["aerial","striker"],"waves":[["aerial","aerial"],["striker","aerial"],["bruiser","boss"]]},
	{"id":"west_overlook_rescue","title":"WEST OVERLOOK RESCUE","brief":"Protect a rooftop rescue corridor while the extraction beacon is brought back online.","reward":285,"position":Vector3(-62.0, 0.0, 2.0),"enemies":["striker","bruiser"],"waves":[["striker","aerial"],["bruiser","aerial"],["boss"]]},
	{"id":"eastline_relay","title":"EASTLINE RELAY","brief":"Restore the Eastline relay and break the three-stage hostile response before the signal expires.","reward":295,"position":Vector3(64.0, 0.0, 30.0),"enemies":["aerial","bruiser"],"waves":[["aerial","striker"],["aerial","bruiser"],["bruiser","boss"]]},
	{"id":"foundry_blackout","title":"FOUNDRY BLACKOUT","brief":"Secure the Foundry power cabinets and defeat the heavy unit disrupting district services.","reward":305,"position":Vector3(-44.0, 0.0, 50.0),"enemies":["bruiser","striker"],"waves":[["bruiser","striker"],["aerial","striker"],["boss"]]},
	{"id":"helix_containment","title":"HELIX CORE CONTAINMENT","brief":"Hold the Helix perimeter through an escalating aerial and ground assault.","reward":320,"position":Vector3(44.0, 0.0, 50.0),"enemies":["aerial","bruiser"],"waves":[["aerial","striker"],["aerial","bruiser"],["boss","striker"]]},
	{"id":"transit_lockdown","title":"TRANSIT LOCKDOWN","brief":"Keep the transit interchange secure while the last hostile wave attempts to break through.","reward":335,"position":Vector3(-64.0, 0.0, 30.0),"enemies":["striker","aerial"],"waves":[["striker","striker"],["bruiser","aerial"],["boss"]]},
	{"id":"district_standoff","title":"MERIDIAN DISTRICT STANDOFF","brief":"Respond to the district-wide final call and dismantle the combined assault force.","reward":360,"position":Vector3(0.0, 0.0, 0.0),"enemies":["striker","aerial","bruiser"],"waves":[["striker","aerial"],["bruiser","striker"],["boss","aerial"]]}
]

var _city: Node3D
var _markers: Array[Area3D] = []
var _active_marker: Area3D
var _active_contract: Dictionary = {}
var _encounter_enemies: Array[CharacterBody3D] = []
var _encounter_active := false
var _contract_index := 0
var _active_wave_index := 0
var _last_home_visibility := false
var _visibility_transition_count := 0
var completed_count := 0


static func validate_contract_catalog() -> bool:
	var seen_ids: Dictionary = {}
	for contract_value in CONTRACTS:
		if typeof(contract_value) != TYPE_DICTIONARY:
			return false
		var contract: Dictionary = contract_value
		var contract_id := str(contract.get("id", ""))
		if contract_id.is_empty() or seen_ids.has(contract_id):
			return false
		seen_ids[contract_id] = true
		if int(contract.get("reward", 0)) <= 0:
			return false
		var position_value: Variant = contract.get("position", null)
		if typeof(position_value) != TYPE_VECTOR3:
			return false
		var position: Vector3 = position_value
		if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
			return false
		if absf(position.x) > 80.0 or absf(position.z) > 80.0:
			return false
		var waves_value: Variant = contract.get("waves", null)
		if not waves_value is Array or (waves_value as Array).is_empty():
			return false
		var waves: Array = waves_value
		for wave_value in waves:
			if not wave_value is Array or (wave_value as Array).is_empty():
				return false
			for archetype_value in wave_value:
				if not VALID_ENEMY_ARCHETYPES.has(str(archetype_value)):
					return false
	return seen_ids.size() == CONTRACTS.size()

static func get_contract_wave_count() -> int:
	var total := 0
	for contract in CONTRACTS:
		var waves_value: Variant = contract.get("waves", [])
		if waves_value is Array:
			total += (waves_value as Array).size()
	return total

func configure(city: Node3D) -> void:
	_city = city

func _ready() -> void:
	add_to_group("side_mission_spawner")
	_build_marker_pool()
	var catalog_valid := validate_contract_catalog()
	print("SIDE_CONTRACT_CATALOG=%s|CONTRACTS=%d|WAVES=%d" % [
		"PASS" if catalog_valid else "FAIL", CONTRACTS.size(), get_contract_wave_count()
	])
	if not catalog_valid:
		push_error("Side contract catalogue failed its ID, location, reward or wave validation.")

func _process(_delta: float) -> void:
	var home_visible := _city != null and is_instance_valid(_city) and _city.visible
	if home_visible != _last_home_visibility:
		_apply_home_visibility(home_visible)
		_last_home_visibility = home_visible
		_visibility_transition_count += 1
	if not home_visible:
		return
	var remaining := 0
	for enemy in _encounter_enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		remaining += 1
	if _encounter_active and remaining == 0:
		_advance_contract_wave_or_finish()

func _apply_home_visibility(home_visible: bool) -> void:
	visible = home_visible
	for marker in _markers:
		if not is_instance_valid(marker):
			continue
		var marker_active := home_visible and marker == _active_marker and not _encounter_active
		marker.monitoring = marker_active
		marker.visible = marker_active
	for enemy in _encounter_enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		enemy.set_process(home_visible)
		enemy.set_physics_process(home_visible)
	print("SIDE_MISSION_REGION_VISIBILITY=UPDATED|VISIBLE=%s|TRANSITIONS=%d|MARKERS=%d|ENEMIES=%d" % [
		str(home_visible), _visibility_transition_count, _markers.size(), _encounter_enemies.size()
	])

func _build_marker_pool() -> void:
	for index in range(CONTRACTS.size()):
		var marker := Area3D.new()
		marker.name = "SideContractMarker_%02d" % index
		marker.position = CONTRACTS[index]["position"]
		marker.collision_layer = 0
		marker.collision_mask = 1
		marker.monitoring = false
		marker.monitorable = false
		var collision := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 4.2
		collision.shape = sphere
		marker.add_child(collision)
		var beacon := MeshInstance3D.new()
		beacon.name = "ContractBeacon"
		var beacon_mesh := CylinderMesh.new()
		beacon_mesh.top_radius = 0.18
		beacon_mesh.bottom_radius = 0.52
		beacon_mesh.height = 2.4
		beacon.mesh = beacon_mesh
		beacon.position.y = 1.2
		var beacon_material := StandardMaterial3D.new()
		beacon_material.albedo_color = Color(0.12, 0.78, 1.0)
		beacon_material.emission_enabled = true
		beacon_material.emission = Color(0.08, 0.58, 1.0)
		beacon_material.emission_energy_multiplier = 1.4
		beacon.material_override = beacon_material
		marker.add_child(beacon)
		var ring := MeshInstance3D.new()
		ring.name = "ContractGroundRing"
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 1.15
		ring_mesh.outer_radius = 1.38
		ring.mesh = ring_mesh
		ring.position.y = 0.12
		ring.material_override = beacon_material
		marker.add_child(ring)
		marker.body_entered.connect(_on_marker_body_entered.bind(index))
		marker.visible = false
		add_child(marker)
		_markers.append(marker)

func accept_next_contract() -> bool:
	if not _active_contract.is_empty() or _city == null or not is_instance_valid(_city) or not _city.visible or _markers.is_empty():
		return false
	var marker_index := posmod(_contract_index, _markers.size())
	_active_contract = CONTRACTS[marker_index].duplicate(true)
	_active_wave_index = 0
	_active_marker = _markers[marker_index]
	_encounter_active = false
	_contract_index += 1
	_active_marker.visible = true
	_active_marker.monitoring = true
	_city.call("set_waypoint", "SIDE: " + str(_active_contract["title"]), _active_contract["position"])
	return true

func _on_marker_body_entered(body: Node3D, marker_index: int) -> void:
	if body == null or not body.is_in_group("player") or marker_index < 0 or marker_index >= _markers.size():
		return
	if _active_contract.is_empty() or _active_marker != _markers[marker_index] or _encounter_active:
		return
	_encounter_active = true
	_active_marker.monitoring = false
	_active_marker.visible = false
	_city.call("set_waypoint", "ELIMINATE: " + str(_active_contract["title"]), _active_marker.global_position)
	_spawn_contract_encounter()

func _spawn_contract_encounter() -> void:
	_clear_encounter_enemies()
	if _active_contract.is_empty():
		return
	var enemy_types: Variant = _active_contract.get("enemies", [])
	var waves_value: Variant = _active_contract.get("waves", [])
	if waves_value is Array and not (waves_value as Array).is_empty():
		var waves: Array = waves_value
		_active_wave_index = clampi(_active_wave_index, 0, waves.size() - 1)
		enemy_types = waves[_active_wave_index]
	if typeof(enemy_types) != TYPE_ARRAY:
		return
	var spawn_origin := _active_marker.global_position if _active_marker != null and is_instance_valid(_active_marker) else global_position
	for index in range(enemy_types.size()):
		var enemy := MissionEnemy.new() as CharacterBody3D
		if enemy == null:
			continue
		var archetype := str(enemy_types[index])
		if not enemy.has_method("configure_archetype"):
			enemy.free()
			continue
		enemy.call("configure_archetype", archetype)
		enemy.set("defeated_removes_target", true)
		enemy.name = "SideContractHostile_%02d" % index
		add_child(enemy)
		var offset: Vector3 = ENEMY_OFFSETS[index % ENEMY_OFFSETS.size()]
		enemy.global_position = spawn_origin + offset
		_encounter_enemies.append(enemy)

func _clear_encounter_enemies() -> void:
	for enemy in _encounter_enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			enemy.queue_free()
	_encounter_enemies.clear()

func _count_remaining_enemies() -> int:
	var remaining := 0
	for enemy in _encounter_enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			remaining += 1
	return remaining

func _advance_contract_wave_or_finish() -> void:
	if _active_contract.is_empty():
		return
	var waves_value: Variant = _active_contract.get("waves", [])
	if waves_value is Array:
		var waves: Array = waves_value
		if _active_wave_index + 1 < waves.size():
			_active_wave_index += 1
			_spawn_contract_encounter()
			var spawn_position := _active_marker.global_position if _active_marker != null and is_instance_valid(_active_marker) else global_position
			if _city != null and is_instance_valid(_city):
				_city.call("set_waypoint", "WAVE %d: %s" % [_active_wave_index + 1, str(_active_contract["title"])], spawn_position)
			print("SIDE_CONTRACT_WAVE_STARTED=%d/%d|ENEMIES=%d" % [_active_wave_index + 1, waves.size(), _encounter_enemies.size()])
			return
	_complete_active_contract()

func _complete_active_contract() -> void:
	if _active_contract.is_empty():
		return
	var title := str(_active_contract.get("title", "SIDE CONTRACT"))
	var reward := int(_active_contract.get("reward", 0))
	if _city != null and is_instance_valid(_city):
		_city.set("credits", int(_city.get("credits")) + reward)
		var waypoint_name := str(_city.get("waypoint_name"))
		if waypoint_name.begins_with("SIDE:") or waypoint_name.begins_with("ELIMINATE:"):
			_city.call("set_waypoint", "", Vector3.ZERO)
	completed_count += 1
	_clear_encounter_enemies()
	_encounter_active = false
	_active_marker = null
	_active_contract.clear()
	_active_wave_index = 0
	contract_completed.emit(title, reward, completed_count)

func get_active_status_text() -> String:
	if _active_contract.is_empty():
		return ""
	var title := str(_active_contract.get("title", "ACTIVE"))
	if _encounter_active:
		var waves_value: Variant = _active_contract.get("waves", [])
		var wave_count: int = waves_value.size() if waves_value is Array else 1
		return "SIDE FIGHT: %s  //  WAVE %d/%d  //  %d HOSTILES" % [title, _active_wave_index + 1, wave_count, _count_remaining_enemies()]
	return "SIDE OBJECTIVE: " + title + "  //  REACH BEACON"

func get_save_data() -> Dictionary:
	return {
		"contract_index": _contract_index,
		"completed_count": completed_count,
		"active_contract_id": str(_active_contract.get("id", "")),
		"encounter_active": _encounter_active,
		"wave_index": _active_wave_index
	}

func load_save_data(data: Dictionary) -> void:
	_clear_encounter_enemies()
	if _active_marker != null and is_instance_valid(_active_marker):
		_active_marker.monitoring = false
		_active_marker.visible = false
	_contract_index = maxi(0, int(data.get("contract_index", _contract_index)))
	completed_count = maxi(0, int(data.get("completed_count", completed_count)))
	_active_contract.clear()
	_active_marker = null
	_encounter_active = false
	_active_wave_index = maxi(0, int(data.get("wave_index", 0)))
	var active_id := str(data.get("active_contract_id", ""))
	if active_id.is_empty():
		return
	for index in range(CONTRACTS.size()):
		var contract: Dictionary = CONTRACTS[index]
		if str(contract.get("id", "")) != active_id or index >= _markers.size():
			continue
		_active_contract = contract.duplicate(true)
		_active_marker = _markers[index]
		_encounter_active = bool(data.get("encounter_active", false))
		var home_visible := _city != null and is_instance_valid(_city) and _city.visible
		_active_marker.visible = home_visible and not _encounter_active
		_active_marker.monitoring = home_visible and not _encounter_active
		if home_visible != _last_home_visibility:
			_apply_home_visibility(home_visible)
			_last_home_visibility = home_visible
		if _encounter_active:
			_spawn_contract_encounter()
			if _city != null and is_instance_valid(_city):
				_city.call("set_waypoint", "ELIMINATE: " + str(_active_contract["title"]), _active_marker.global_position)
		elif _city != null and is_instance_valid(_city):
			_city.call("set_waypoint", "SIDE: " + str(_active_contract["title"]), _active_contract["position"])
		return
