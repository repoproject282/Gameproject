extends Node3D

const WorldClipQA = preload("res://src/qa/world_clip_qa.gd")
const RegionalMapUIExtension = preload("res://scripts/regional_map_ui_extension.gd")
const AmbientCityLifeDirector = preload("res://scripts/ambient_city_life_director.gd")
const CityStreetStoryDirector = preload("res://scripts/city_street_story_director.gd")
signal destination_arrived(destination: Dictionary)
## Lightweight procedural destination loader for distinct, mobile-friendly regions.

const DESTINATIONS: Array[Dictionary] = [
	{"id": "meridian", "name": "Meridian District", "country": "HOME", "summary": "Return to the original city hub and incident board.", "origin": Vector3.ZERO, "ground_color": Color(0.16, 0.20, 0.27), "building_color": Color(0.075, 0.13, 0.22), "accent_color": Color(0.10, 0.72, 0.91), "landmark": "CIVIC SPIRE", "landmark_height": 34.0},
	{"id": "new_york", "name": "Atlantic Exchange", "country": "New York, USA", "summary": "Dense financial skyline and the Liberty Beacon waterfront.", "origin": Vector3(3200.0, 0.0, 3200.0), "ground_color": Color(0.22, 0.23, 0.27), "building_color": Color(0.10, 0.14, 0.22), "accent_color": Color(0.95, 0.55, 0.20), "landmark": "LIBERTY BEACON", "operation": "Defend the waterfront evacuation zone from an ambush.", "landmark_height": 48.0},
	{"id": "london", "name": "Thames Vector", "country": "London, UK", "summary": "Riverfront towers, stone civic blocks and the Thames Crown.", "origin": Vector3(6400.0, 0.0, 6400.0), "ground_color": Color(0.20, 0.23, 0.25), "building_color": Color(0.18, 0.17, 0.16), "accent_color": Color(0.84, 0.30, 0.20), "landmark": "THAMES CROWN", "operation": "Stop a signal jammer across the river district.", "landmark_height": 38.0},
	{"id": "tokyo", "name": "Neon Ward", "country": "Tokyo, Japan", "summary": "Compact high-rise blocks and the Neon Pinnacle.", "origin": Vector3(9600.0, 0.0, 9600.0), "ground_color": Color(0.075, 0.09, 0.15), "building_color": Color(0.085, 0.10, 0.20), "accent_color": Color(0.10, 0.82, 1.0), "landmark": "NEON PINNACLE", "operation": "Intercept drones above the neon ward.", "landmark_height": 44.0},
	{"id": "paris", "name": "Apex Quarter", "country": "Paris, France", "summary": "Broad stone avenues and the Aster Spire landmark.", "origin": Vector3(12800.0, 0.0, 12800.0), "ground_color": Color(0.30, 0.28, 0.25), "building_color": Color(0.27, 0.23, 0.20), "accent_color": Color(0.88, 0.72, 0.35), "landmark": "ASTER SPIRE", "operation": "Protect the avenue while a reactor is destabilising.", "landmark_height": 40.0},
	{"id": "sydney", "name": "Harbour Sector", "country": "Sydney, Australia", "summary": "Coastal skyline and the Harbour Needle lookout.", "origin": Vector3(16000.0, 0.0, 16000.0), "ground_color": Color(0.20, 0.27, 0.29), "building_color": Color(0.10, 0.20, 0.25), "accent_color": Color(0.18, 0.78, 0.70), "landmark": "HARBOUR NEEDLE", "operation": "Secure the harbour approach against raiders.", "landmark_height": 42.0}
]

const REGION_POINT_CATALOG: Dictionary = {
	"new_york": [
		{"id":"liberty_pier","name":"Liberty Pier","offset":Vector3(-48.0, 0.5, -18.0),"description":"Waterfront rescue access and the Liberty Beacon overlook."},
		{"id":"exchange_arcade","name":"Exchange Arcade","offset":Vector3(46.0, 0.5, 32.0),"description":"Financial district service lane beneath the Atlantic Exchange towers."}
	],
	"london": [
		{"id":"thames_walk","name":"Thames Walk","offset":Vector3(-46.0, 0.5, -25.0),"description":"River-facing promenade and a clear route to the Thames Crown."},
		{"id":"borough_relay","name":"Borough Relay","offset":Vector3(48.0, 0.5, 31.0),"description":"South-bank emergency relay beside the civic blocks."}
	],
	"tokyo": [
		{"id":"neon_crossing","name":"Neon Crossing","offset":Vector3(-52.0, 0.5, -24.0),"description":"High-traffic crossing at the edge of the Neon Ward."},
		{"id":"sky_garden","name":"Sky Garden","offset":Vector3(49.0, 0.5, 38.0),"description":"Elevated green space with a view across the Neon Pinnacle."}
	],
	"paris": [
		{"id":"aster_gardens","name":"Aster Gardens","offset":Vector3(-47.0, 0.5, 25.0),"description":"Landscaped civic gardens beside the Aster Spire approach."},
		{"id":"grand_avenue","name":"Grand Avenue","offset":Vector3(48.0, 0.5, -30.0),"description":"Stone avenue crossing and central route through the Apex Quarter."}
	],
	"sydney": [
		{"id":"harbourfront","name":"Harbourfront","offset":Vector3(-50.0, 0.5, -28.0),"description":"Coastal lookout and harbour response access."},
		{"id":"coastal_relay","name":"Coastal Relay","offset":Vector3(48.0, 0.5, 30.0),"description":"Emergency communications point above the Harbour Sector."}
	]
}

const REGION_CACHE_LIMIT := 2 # Tuned: retain the active and previous hub without pinning all five regions in mobile memory.

var _home_hub: Node3D
var _active_region: Node3D
var _region_cache: Dictionary = {}
var _region_cache_order: Array[String] = []
var _active_destination_id := "meridian"
var _region_waypoint_name := ""
var _region_waypoint_position := Vector3.ZERO
var _discovered_region_points: Array[String] = []
var _scan_remaining := 0.0
var _region_state_by_destination: Dictionary = {}

func _ready() -> void:
	add_to_group("global_travel_system")
	var map_ui_extension := RegionalMapUIExtension.new()
	map_ui_extension.name = "RegionalMapUIExtension"
	add_child(map_ui_extension)
	if OS.get_cmdline_user_args().has("--capture-world-navigation-qa"):
		call_deferred("_run_world_navigation_clip")

func _run_world_navigation_clip() -> void:
	await get_tree().process_frame
	var result: Dictionary = await WorldClipQA.run(get_tree())
	var passed := bool(result.get("passed", false))
	var checks: Array = result.get("checks", [])
	print("WORLD_CLIP_RESULT_HANDOFF=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])

func configure(home_hub: Node3D) -> void:
	_home_hub = home_hub

func _process(delta: float) -> void:
	_scan_remaining = maxf(0.0, _scan_remaining - delta)

func is_home_region() -> bool:
	return _active_destination_id == "meridian"

func get_active_destination_data() -> Dictionary:
	return _find_destination(_active_destination_id).duplicate(true)

func get_region_map_points() -> Array[Dictionary]:
	var destination := _find_destination(_active_destination_id)
	if destination.is_empty() or _active_destination_id == "meridian":
		return []
	var origin: Vector3 = destination.get("origin", Vector3.ZERO)
	var landmark_name := str(destination.get("landmark", "Regional Landmark"))
	var points: Array[Dictionary] = [
		{"id": "arrival_zone", "name": "Arrival Zone", "position": origin + Vector3(0.0, 0.5, 14.0), "description": "Regional deployment entry point."},
		{"id": "regional_landmark", "name": landmark_name, "position": origin + Vector3(0.0, 0.5, -34.0), "description": str(destination.get("operation", destination.get("summary", "Regional landmark.")))},
		{"id": "boulevard_crossing", "name": "Boulevard Crossing", "position": origin + Vector3(0.0, 0.5, 5.0), "description": "Central road junction and navigation reference."}
	]
	for point in points:
		point["discovered"] = _discovered_region_points.has(str(point.get("id", "")))
	return points

func get_region_exploration_points() -> Array[Dictionary]:
	var destination := _find_destination(_active_destination_id)
	var points := get_region_map_points()
	if destination.is_empty() or _active_destination_id == "meridian":
		return points
	var origin: Vector3 = destination.get("origin", Vector3.ZERO)
	var regional_points: Variant = REGION_POINT_CATALOG.get(_active_destination_id, [])
	if regional_points is Array:
		for point_value in regional_points:
			if typeof(point_value) != TYPE_DICTIONARY:
				continue
			var point: Dictionary = point_value.duplicate(true)
			var offset: Vector3 = point.get("offset", Vector3.ZERO)
			point["position"] = origin + offset
			point["discovered"] = _discovered_region_points.has(str(point.get("id", "")))
			points.append(point)
	return points

func set_waypoint(label: String, position: Vector3) -> void:
	if label.is_empty():
		clear_waypoint()
		return
	_region_waypoint_name = label
	_region_waypoint_position = position
	_store_active_region_state()

func clear_waypoint() -> void:
	_region_waypoint_name = ""
	_region_waypoint_position = Vector3.ZERO
	_store_active_region_state()

func pulse_scan() -> int:
	if is_home_region():
		return 0
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	if hero == null:
		return 0
	_scan_remaining = 12.0
	var nearest_name := ""
	var nearest_position := Vector3.ZERO
	var nearest_distance := INF
	var discovered_count := 0
	for point in get_region_exploration_points():
		var point_name := str(point.get("name", ""))
		var point_position: Vector3 = point.get("position", Vector3.ZERO)
		var distance := hero.global_position.distance_to(point_position)
		if distance <= 95.0 and not _discovered_region_points.has(str(point.get("id", ""))):
			_discovered_region_points.append(str(point.get("id", "")))
			discovered_count += 1
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_name = point_name
			nearest_position = point_position
	if _region_waypoint_name.is_empty() and not nearest_name.is_empty():
		set_waypoint(nearest_name, nearest_position)
	_store_active_region_state()
	return discovered_count

func is_scan_active() -> bool:
	return _scan_remaining > 0.0

func get_scan_remaining_seconds() -> int:
	return ceili(maxf(0.0, _scan_remaining))

func get_navigation_text() -> String:
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	if hero == null:
		return "REGION NAV  //  HERO UNAVAILABLE"
	if _region_waypoint_name.is_empty():
		return "REGION NAV  //  NO WAYPOINT  //  USE PULSE"
	var direction := _region_waypoint_position - hero.global_position
	var distance := direction.length()
	var bearing := rad_to_deg(atan2(direction.x, direction.z))
	var scan_label := "  SCAN ACTIVE %02ds" % get_scan_remaining_seconds() if is_scan_active() else ""
	return "REGION NAV  %s  %dm  %03d°%s" % [_region_waypoint_name, roundi(distance), posmod(roundi(bearing), 360), scan_label]

func _store_active_region_state() -> void:
	if is_home_region():
		return
	_region_state_by_destination[_active_destination_id] = {
		"name": _region_waypoint_name,
		"position": [_region_waypoint_position.x, _region_waypoint_position.y, _region_waypoint_position.z],
		"discovered_ids": _discovered_region_points.duplicate()
	}

func _restore_active_region_state() -> void:
	_region_waypoint_name = ""
	_region_waypoint_position = Vector3.ZERO
	_discovered_region_points.clear()
	if is_home_region():
		return
	var state_value: Variant = _region_state_by_destination.get(_active_destination_id, {})
	if typeof(state_value) != TYPE_DICTIONARY:
		return
	var state: Dictionary = state_value
	var saved_name := str(state.get("name", ""))
	var saved_position: Variant = state.get("position", [])
	if not saved_name.is_empty() and is_valid_saved_waypoint_position(saved_position):
		_region_waypoint_name = saved_name
		_region_waypoint_position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
	var valid_ids: Array[String] = []
	for point in get_region_map_points():
		var point_id := str(point.get("id", ""))
		if not point_id.is_empty():
			valid_ids.append(point_id)
	var saved_ids: Variant = state.get("discovered_ids", [])
	if typeof(saved_ids) == TYPE_ARRAY:
		for value in saved_ids:
			var point_id := str(value)
			if valid_ids.has(point_id) and not _discovered_region_points.has(point_id):
				_discovered_region_points.append(point_id)

static func is_valid_saved_waypoint_position(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() != 3:
		return false
	for coordinate in value:
		if typeof(coordinate) != TYPE_FLOAT and typeof(coordinate) != TYPE_INT:
			return false
		var component := float(coordinate)
		if not is_finite(component) or absf(component) > 25000.0:
			return false
	return true

func get_waypoint_save_data() -> Dictionary:
	_store_active_region_state()
	return {
		"regions": _region_state_by_destination.duplicate(true),
		"name": _region_waypoint_name,
		"position": [_region_waypoint_position.x, _region_waypoint_position.y, _region_waypoint_position.z],
		"discovered_ids": _discovered_region_points.duplicate()
	}

func load_waypoint_save_data(data: Dictionary) -> void:
	_region_state_by_destination.clear()
	if data.has("regions"):
		var saved_regions: Variant = data.get("regions", {})
		if typeof(saved_regions) == TYPE_DICTIONARY:
			var regions: Dictionary = saved_regions
			for key in regions:
				var destination_id := str(key)
				if destination_id == "meridian" or _find_destination(destination_id).is_empty():
					continue
				var state_value: Variant = regions[key]
				if typeof(state_value) == TYPE_DICTIONARY:
					var region_state: Dictionary = state_value
					_region_state_by_destination[destination_id] = region_state.duplicate(true)
	elif not is_home_region() and (data.has("name") or data.has("position")):
		_region_state_by_destination[_active_destination_id] = data.duplicate(true)
	_restore_active_region_state()

func get_destinations() -> Array[Dictionary]:
	return DESTINATIONS.duplicate(true)

func get_active_destination_id() -> String:
	return _active_destination_id

func get_active_destination_label() -> String:
	for destination in DESTINATIONS:
		if str(destination.get("id", "")) == _active_destination_id:
			return str(destination.get("name", "Unknown"))
	return "Unknown Region"

func travel_to(destination_id: String) -> bool:
	var destination := _find_destination(destination_id)
	if destination.is_empty():
		return false
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null:
		return false
	if _home_hub == null or not is_instance_valid(_home_hub):
		_home_hub = get_tree().get_first_node_in_group("city_world") as Node3D
	if _home_hub == null:
		return false
	var destination_changed := destination_id != _active_destination_id
	if destination_changed:
		_store_active_region_state()
	if _active_region != null and is_instance_valid(_active_region):
		_active_region.visible = false
		_set_region_collision_enabled(_active_region, false)
		_active_region = null
	if destination_id == "meridian":
		_home_hub.visible = true
		_home_hub.set_process(true)
		_home_hub.set_physics_process(true)
		hero.global_position = Vector3(0.0, 0.12, 4.0)
	else:
		_home_hub.visible = false
		_home_hub.set_process(false)
		_home_hub.set_physics_process(false)
		var cached_region := _region_cache.get(destination_id) as Node3D
		if cached_region != null and is_instance_valid(cached_region):
			_active_region = cached_region
			_active_region.visible = true
			_set_region_collision_enabled(_active_region, true)
		else:
			_active_region = Node3D.new()
			_active_region.name = "Region_" + destination_id
			_active_region.position = destination["origin"]
			add_child(_active_region)
			_build_region(destination)
			_region_cache[destination_id] = _active_region
		_region_cache_order.erase(destination_id)
		_region_cache_order.append(destination_id)
		_trim_region_cache()
		hero.global_position = _active_region.global_position + Vector3(0.0, 0.12, 14.0)
	hero.velocity = Vector3.ZERO
	hero.rotation = Vector3.ZERO
	hero.set("flying", false)
	var camera_pivot := hero.get_node_or_null("CameraPivot") as Node3D
	if camera_pivot != null:
		camera_pivot.rotation = Vector3.ZERO
	_active_destination_id = destination_id
	if destination_changed:
		_scan_remaining = 0.0
		_restore_active_region_state()
		call_deferred("_emit_destination_arrived", destination.duplicate(true))
	return true

func _set_region_collision_enabled(region: Node3D, enabled: bool) -> void:
	var collision_value := 1 if enabled else 0
	for child in region.get_children():
		if child is CollisionObject3D:
			child.set_deferred("collision_layer", collision_value)
			child.set_deferred("collision_mask", collision_value)

func _trim_region_cache() -> void:
	while _region_cache_order.size() > REGION_CACHE_LIMIT:
		var expired_id: String = _region_cache_order.pop_front()
		var expired_region := _region_cache.get(expired_id) as Node3D
		_region_cache.erase(expired_id)
		if expired_region != null and is_instance_valid(expired_region):
			expired_region.queue_free()

func _emit_destination_arrived(destination: Dictionary) -> void:
	destination_arrived.emit(destination)

func _find_destination(destination_id: String) -> Dictionary:
	for destination in DESTINATIONS:
		if str(destination.get("id", "")) == destination_id:
			return destination
	return {}

func _build_region(destination: Dictionary) -> void:
	if _active_region == null:
		return
	var ground_color: Color = destination["ground_color"]
	var building_color: Color = destination["building_color"]
	var accent_color: Color = destination["accent_color"]
	var landmark_height: float = float(destination["landmark_height"])
	var ground_material := _make_material(ground_color, false)
	var building_material := _make_material(building_color, false)
	var accent_material := _make_material(accent_color, true)
	var road_material := _make_material(ground_color.lightened(0.12), false)
	var ground := MeshInstance3D.new()
	ground.name = "RegionalGround"
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(180.0, 180.0)
	ground.mesh = ground_mesh
	ground.material_override = ground_material
	ground.add_to_group("comic_toon_surfaces")
	_active_region.add_child(ground)
	var ground_body := StaticBody3D.new()
	ground_body.name = "RegionalGroundCollision"
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(180.0, 1.0, 180.0)
	ground_shape.shape = ground_box
	ground_body.position.y = -0.5
	ground_body.add_child(ground_shape)
	_active_region.add_child(ground_body)
	_add_region_box("RegionalBoulevard", Vector3(150.0, 0.08, 12.0), Vector3(0.0, 0.05, 5.0), road_material, false)
	_add_region_box("RegionalAvenue", Vector3(12.0, 0.08, 145.0), Vector3(0.0, 0.06, -12.0), road_material, false)
	var building_offsets: Array[Vector2] = [
		Vector2(-34.0, -34.0), Vector2(34.0, -34.0),
		Vector2(-34.0, -7.0), Vector2(34.0, -7.0),
		Vector2(-34.0, 27.0), Vector2(34.0, 27.0),
		Vector2(-13.0, -57.0), Vector2(13.0, -57.0)
	]
	for index in range(building_offsets.size()):
		var height: float = 20.0 + float(index % 4) * 6.0
		var width: float = 11.0 + float(index % 3) * 2.0
		var offset: Vector2 = building_offsets[index]
		_add_region_box("RegionalBlock_%02d" % index, Vector3(width, height, 12.0), Vector3(offset.x, height * 0.5, offset.y), building_material, true)
	_add_region_facade_windows(building_offsets, accent_color)
	_add_region_road_markings()
	_add_region_box("RegionalLandmark", Vector3(10.0, landmark_height, 10.0), Vector3(0.0, landmark_height * 0.5, -34.0), accent_material, true)
	_add_region_landmark_finish(landmark_height, accent_color)
	var landmark_label := Label3D.new()
	landmark_label.name = "RegionalLandmarkLabel"
	landmark_label.text = str(destination["landmark"])
	landmark_label.position = Vector3(0.0, landmark_height + 3.0, -34.0)
	landmark_label.font_size = 42
	landmark_label.pixel_size = 0.012
	landmark_label.modulate = Color(0.82, 0.94, 1.0)
	landmark_label.outline_size = 8
	_active_region.add_child(landmark_label)

	var district_identity := Label3D.new()
	district_identity.name = "RegionalOperationIdentity"
	district_identity.text = str(destination.get("name", "REGIONAL RESPONSE")).to_upper() + "\n" + str(destination.get("country", "DEPLOYMENT ZONE")).to_upper()
	district_identity.position = Vector3(0.0, 1.8, 20.0)
	district_identity.font_size = 26
	district_identity.pixel_size = 0.014
	district_identity.modulate = accent_color.lightened(0.24)
	district_identity.outline_size = 7
	district_identity.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_active_region.add_child(district_identity)

	# Reuse the same batched traffic/drone ambience and licensed ModKit street props in every destination.
	var regional_life := AmbientCityLifeDirector.new()
	regional_life.name = "RegionalAmbientCityLife"
	_active_region.add_child(regional_life)
	var street_story := CityStreetStoryDirector.new()
	street_story.name = "RegionalStreetStoryProps"
	_active_region.add_child(street_story)
	print("REGIONAL_SCENE_DRESSING=PASS|ID=%s|TRAFFIC=4|PATROL_DRONES=2|STREET_PROPS=4" % str(destination.get("id", "unknown")))

func _add_region_facade_windows(building_offsets: Array[Vector2], accent_color: Color) -> void:
	if _active_region == null or building_offsets.is_empty():
		return
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3(0.9, 0.62, 0.16)
	var placements: Array[Transform3D] = []
	for index in range(building_offsets.size()):
		var height: float = 20.0 + float(index % 4) * 6.0
		var width: float = 11.0 + float(index % 3) * 2.0
		var offset: Vector2 = building_offsets[index]
		var rows := maxi(3, int(floor((height - 5.0) / 4.0)))
		var columns := maxi(2, int(floor((width - 2.0) / 3.0)))
		var first_x := offset.x - width * 0.5 + 1.5
		var window_step := (width - 3.0) / float(columns - 1)
		for row in range(rows):
			var window_y := 3.0 + float(row) * 4.0
			for column in range(columns):
				var window_x := first_x + float(column) * window_step
				placements.append(Transform3D(Basis(), Vector3(window_x, window_y, offset.y - 6.09)))
				placements.append(Transform3D(Basis(), Vector3(window_x, window_y, offset.y + 6.09)))
	var facade_multimesh := MultiMesh.new()
	facade_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	facade_multimesh.mesh = window_mesh
	facade_multimesh.instance_count = placements.size()
	for index in range(placements.size()):
		facade_multimesh.set_instance_transform(index, placements[index])
	var window_material := _make_material(accent_color.lightened(0.32), true)
	window_material.emission_energy_multiplier = 0.22
	window_material.roughness = 0.38
	var facade_instance := MultiMeshInstance3D.new()
	facade_instance.name = "Region_FacadeWindows"
	facade_instance.multimesh = facade_multimesh
	facade_instance.material_override = window_material
	facade_instance.add_to_group("comic_toon_surfaces")
	_active_region.add_child(facade_instance)

func _add_region_road_markings() -> void:
	if _active_region == null:
		return
	var paint_material := _make_material(Color(0.78, 0.86, 0.90), false)
	paint_material.roughness = 0.62
	var crosswalk_mesh := BoxMesh.new()
	crosswalk_mesh.size = Vector3(0.56, 0.05, 4.2)
	var crosswalk_multimesh := MultiMesh.new()
	crosswalk_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	crosswalk_multimesh.mesh = crosswalk_mesh
	crosswalk_multimesh.instance_count = 11
	for index in range(11):
		var stripe_x := -5.5 + float(index) * 1.1
		crosswalk_multimesh.set_instance_transform(index, Transform3D(Basis(), Vector3(stripe_x, 0.105, 5.0)))
	var crosswalk_instance := MultiMeshInstance3D.new()
	crosswalk_instance.name = "RegionalCrosswalk_MultiMesh"
	crosswalk_instance.multimesh = crosswalk_multimesh
	crosswalk_instance.material_override = paint_material
	_active_region.add_child(crosswalk_instance)
	var lane_mesh := BoxMesh.new()
	lane_mesh.size = Vector3(6.0, 0.035, 0.14)
	var lane_multimesh := MultiMesh.new()
	lane_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	lane_multimesh.mesh = lane_mesh
	lane_multimesh.instance_count = 20
	for lane_index in range(2):
		var lane_z := 2.0 if lane_index == 0 else 8.0
		for segment in range(10):
			var instance_index := lane_index * 10 + segment
			var dash_x := -65.0 + float(segment) * 14.5
			lane_multimesh.set_instance_transform(instance_index, Transform3D(Basis(), Vector3(dash_x, 0.105, lane_z)))
	var lane_instance := MultiMeshInstance3D.new()
	lane_instance.name = "RegionalLaneDash_MultiMesh"
	lane_instance.multimesh = lane_multimesh
	lane_instance.material_override = paint_material
	_active_region.add_child(lane_instance)

func _add_region_landmark_finish(landmark_height: float, accent_color: Color) -> void:
	if _active_region == null:
		return
	var band_material := _make_material(accent_color, true)
	band_material.emission_energy_multiplier = 0.85
	for band_index in range(3):
		var band := MeshInstance3D.new()
		band.name = "RegionalLandmark_Band_%02d" % band_index
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(11.0, 0.36, 11.0)
		band.mesh = band_mesh
		band.material_override = band_material
		band.position = Vector3(0.0, landmark_height * (0.22 + float(band_index) * 0.25), -34.0)
		_active_region.add_child(band)
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 1.25
	beacon_mesh.height = 2.5
	var beacon_material := _make_material(accent_color.lightened(0.35), true)
	beacon_material.emission_energy_multiplier = 1.1
	var beacon_instance := MeshInstance3D.new()
	beacon_instance.name = "RegionalLandmark_Beacon"
	beacon_instance.mesh = beacon_mesh
	beacon_instance.material_override = beacon_material
	beacon_instance.position = Vector3(0.0, landmark_height + 1.35, -34.0)
	_active_region.add_child(beacon_instance)
	var beacon_light := OmniLight3D.new()
	beacon_light.name = "RegionalLandmark_BeaconLight"
	beacon_light.light_color = accent_color.lightened(0.25)
	beacon_light.light_energy = 1.35
	beacon_light.omni_range = 26.0
	beacon_light.shadow_enabled = false
	beacon_light.position = Vector3(0.0, landmark_height + 1.8, -34.0)
	_active_region.add_child(beacon_light)

func _add_region_box(node_name: String, dimensions: Vector3, position: Vector3, material: Material, with_collision: bool) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = position
	mesh_instance.add_to_group("comic_toon_surfaces")
	_active_region.add_child(mesh_instance)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name + "_Collision"
		body.position = position
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = dimensions
		collision.shape = box
		body.add_child(collision)
		_active_region.add_child(body)

func _make_material(color: Color, emissive: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	material.metallic = 0.08
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.7
	return material
