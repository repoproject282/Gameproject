extends RefCounted
## Modular in-game regional navigation clip checks.
## Call run() after the main scene has initialized its hero, HUD and travel manager.

static func run(tree: SceneTree) -> Dictionary:
	var checks: Array[Dictionary] = []
	var keyframe_sequence: Array[int] = []
	if tree == null:
		return _finish(checks, false)
	var travel := tree.get_first_node_in_group("global_travel_system")
	var hero := tree.get_first_node_in_group("player") as CharacterBody3D
	var hub := tree.get_first_node_in_group("city_world") as Node3D
	if travel == null or hero == null or hub == null:
		checks.append({"name": "world_clip_live_dependencies", "passed": false})
		return _finish(checks, false)
	var map_label := hub.get("map_label") as Label
	var map_layer := hub.get("map_layer") as CanvasLayer
	var map_column: VBoxContainer
	var panel: PanelContainer
	if map_label != null:
		map_column = map_label.get_parent() as VBoxContainer
	if map_column != null:
		panel = map_column.get_parent() as PanelContainer
	var map_viewport := hub.get_viewport()
	await tree.process_frame
	var viewport_rect := map_viewport.get_visible_rect() if map_viewport != null else Rect2()
	var viewport_size := viewport_rect.size
	var map_was_visible := bool(hub.get("map_visible"))
	if not map_was_visible:
		hub.call("toggle_map")
	await tree.process_frame
	await tree.process_frame
	var panel_rect := panel.get_global_rect() if panel != null else Rect2()
	var panel_visible_in_tree := panel != null and panel.is_visible_in_tree()
	var map_layer_visible := map_layer != null and map_layer.visible
	var map_bounds_ok := panel != null and map_layer_visible and panel.position.x >= 0.0 and panel.position.y >= 0.0
	if panel != null:
		map_bounds_ok = map_bounds_ok and panel.size.x > 0.0 and panel.size.y > 0.0
		map_bounds_ok = map_bounds_ok and panel.custom_minimum_size.x <= viewport_size.x - 1.0
		map_bounds_ok = map_bounds_ok and panel_rect.size.x > 0.0 and panel_rect.size.y > 0.0
		map_bounds_ok = map_bounds_ok and panel_rect.position.x >= -1.0 and panel_rect.position.y >= -1.0
		map_bounds_ok = map_bounds_ok and panel_rect.end.x <= viewport_size.x + 1.0 and panel_rect.end.y <= viewport_size.y + 1.0
	var map_feedback_ok := bool(hub.get("map_visible")) and map_layer_visible and panel_visible_in_tree
	map_feedback_ok = map_feedback_ok and map_label != null and map_label.text.contains("FIELD MAP")
	var map_layout_diagnostics := {
		"viewport_rect": str(viewport_rect),
		"panel_found": panel != null,
		"panel_path": str(panel.get_path()) if panel != null else "<missing>",
		"panel_global_rect": str(panel_rect),
		"panel_size": str(panel.size if panel != null else Vector2.ZERO),
		"panel_position": str(panel.position if panel != null else Vector2.ZERO),
		"panel_minimum_size": str(panel.custom_minimum_size if panel != null else Vector2.ZERO),
		"map_layer_visible": map_layer_visible,
		"panel_visible_in_tree": panel_visible_in_tree,
		"map_visible": bool(hub.get("map_visible")),
		"map_title": map_label.text if map_label != null else "<missing>"
	}
	print("WORLD_CLIP_MAP_LAYOUT=%s" % JSON.stringify(map_layout_diagnostics))
	checks.append({"name": "world_clip_mobile_map_panel_bounds", "passed": map_bounds_ok, "viewport": str(viewport_rect), "panel_rect": str(panel_rect), "panel_visible": panel_visible_in_tree})
	_emit_keyframe(keyframe_sequence, 0, "MOBILE_MAP_PANEL_LAYOUT")
	checks.append({"name": "world_clip_map_open_and_title_feedback", "passed": map_feedback_ok, "map_visible": bool(hub.get("map_visible")), "map_layer_visible": map_layer_visible, "panel_found": panel != null, "panel_visible": panel_visible_in_tree, "title": map_label.text if map_label != null else "<missing>"})
	var open_panel_rect := panel_rect
	var open_bounds_ok := map_feedback_ok and panel != null
	if panel != null:
		open_bounds_ok = open_bounds_ok and open_panel_rect.size.x > 0.0 and open_panel_rect.size.y > 0.0
		open_bounds_ok = open_bounds_ok and open_panel_rect.position.x >= -1.0 and open_panel_rect.position.y >= -1.0
		open_bounds_ok = open_bounds_ok and open_panel_rect.end.x <= viewport_size.x + 1.0 and open_panel_rect.end.y <= viewport_size.y + 1.0
	checks.append({"name": "world_clip_open_map_panel_viewport_fit", "passed": open_bounds_ok, "viewport": str(viewport_rect), "panel_rect": str(open_panel_rect)})
	_emit_keyframe(keyframe_sequence, 1, "FIELD_MAP_OPEN_AND_VIEWPORT_FIT")
	var original_waypoint_name := str(hub.get("waypoint_name"))
	var original_waypoint_position: Vector3 = hub.get("waypoint_position")
	hub.call("set_waypoint", "CIVIC SPIRE", Vector3(-42.0, 0.0, -42.0))
	var selected_nav := str(hub.call("get_navigation_text"))
	var selected_feedback := map_label != null and selected_nav.contains("CIVIC SPIRE") and map_label.text.contains("ACTIVE WAYPOINT: CIVIC SPIRE")
	hub.call("_clear_waypoint")
	var cleared_nav := str(hub.call("get_navigation_text"))
	var cleared_feedback := map_label != null and cleared_nav.contains("NO WAYPOINT") and map_label.text.contains("ACTIVE WAYPOINT: NONE")
	if not original_waypoint_name.is_empty():
		hub.call("set_waypoint", original_waypoint_name, original_waypoint_position)
	else:
		hub.call("_clear_waypoint")
	checks.append({"name": "world_clip_waypoint_select_clear_feedback", "passed": selected_feedback and cleared_feedback})
	_emit_keyframe(keyframe_sequence, 2, "WAYPOINT_SELECT_AND_CLEAR_FEEDBACK")
	var environment_counts := {"district_towers": 0, "rooftop_beacons": 0, "street_lamps": 0, "tree_crowns": 0, "crosswalks": 0}
	for child in hub.get_children():
		if not child is Node3D:
			continue
		var node_name := str(child.name)
		if node_name.begins_with("District_Tower_Podium_"):
			environment_counts["district_towers"] += 1
		elif node_name.begins_with("Rooftop_Beacon_"):
			environment_counts["rooftop_beacons"] += 1
		elif node_name.begins_with("StreetLamp_Fixture_"):
			environment_counts["street_lamps"] += 1
		elif node_name.begins_with("StreetTree_Crown_"):
			environment_counts["tree_crowns"] += 1
		elif node_name.begins_with("Crosswalk_"):
			environment_counts["crosswalks"] += 1
	var environment_readability_ok := int(environment_counts["district_towers"]) >= 12 and int(environment_counts["rooftop_beacons"]) >= 5 and int(environment_counts["street_lamps"]) >= 8 and int(environment_counts["tree_crowns"]) >= 6 and int(environment_counts["crosswalks"]) >= 20
	checks.append({"name": "world_clip_environment_landmark_street_scale", "passed": environment_readability_ok, "counts": environment_counts})
	_emit_keyframe(keyframe_sequence, 3, "DISTRICT_SKYLINE_AND_STREET_LEVEL_ESTABLISHING_SHOT")
	print("WORLD_CLIP_ENVIRONMENT_COUNTS=%s" % str(environment_counts))
	var architecture_metrics := {"buildings": 0, "windows": 0, "triangles": 0, "surface_batches": 0, "lod_triangles": 0, "lod_batches": 0, "lod_pairs": 0, "collision_bodies": 0, "collision_shapes": 0, "variants": {}}
	var visible_blockout_towers := 0
	for child in hub.get_children():
		var child_name := str(child.name)
		if child_name.begins_with("MeridianArchitecture_Building_"):
			architecture_metrics["buildings"] = int(architecture_metrics["buildings"]) + 1
			architecture_metrics["windows"] = int(architecture_metrics["windows"]) + int(child.get_meta("window_count", 0))
			architecture_metrics["triangles"] = int(architecture_metrics["triangles"]) + int(child.get_meta("triangle_count", 0))
			var variant_value := str(child.get_meta("variant", ""))
			var variants: Dictionary = architecture_metrics["variants"]
			variants[variant_value] = true
			architecture_metrics["variants"] = variants
			var architecture_surface := child.get_node_or_null("Architecture_Surface") as MeshInstance3D
			var low_lod_surface := child.get_node_or_null("Architecture_LowLOD_Surface") as MeshInstance3D
			if architecture_surface != null and architecture_surface.mesh != null:
				architecture_metrics["surface_batches"] = int(architecture_metrics["surface_batches"]) + architecture_surface.mesh.get_surface_count()
			if architecture_surface != null and low_lod_surface != null and low_lod_surface.mesh != null:
				architecture_metrics["lod_batches"] = int(architecture_metrics["lod_batches"]) + low_lod_surface.mesh.get_surface_count()
				architecture_metrics["lod_triangles"] = int(architecture_metrics["lod_triangles"]) + int(child.get_meta("lod_triangle_count", 0))
				var high_triangles := int(child.get_meta("triangle_count", 0))
				var low_triangles := int(child.get_meta("lod_triangle_count", 0))
				var lod_contract_ok := is_equal_approx(architecture_surface.visibility_range_end, 50.0)
				lod_contract_ok = lod_contract_ok and is_equal_approx(architecture_surface.visibility_range_end_margin, 2.0)
				lod_contract_ok = lod_contract_ok and architecture_surface.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				lod_contract_ok = lod_contract_ok and is_equal_approx(low_lod_surface.visibility_range_begin, 50.0)
				lod_contract_ok = lod_contract_ok and is_equal_approx(low_lod_surface.visibility_range_begin_margin, 2.0)
				lod_contract_ok = lod_contract_ok and low_lod_surface.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				lod_contract_ok = lod_contract_ok and is_equal_approx(low_lod_surface.visibility_range_end, 220.0)
				lod_contract_ok = lod_contract_ok and is_equal_approx(low_lod_surface.visibility_range_end_margin, 12.0)
				lod_contract_ok = lod_contract_ok and low_lod_surface.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lod_contract_ok = lod_contract_ok and low_triangles > 0 and low_triangles * 3 < high_triangles
				if lod_contract_ok:
					architecture_metrics["lod_pairs"] = int(architecture_metrics["lod_pairs"]) + 1
		elif child_name.begins_with("District_TaperedTower_"):
			visible_blockout_towers += 1
	var tower_collision_bodies := 0
	var tower_collision_shapes := 0
	var tower_collision_geometry_ok := true
	for tower_index in range(16):
		var tower_body := hub.get_node_or_null("District_Tower_%02d_Collision" % tower_index) as StaticBody3D
		if tower_body == null:
			tower_collision_geometry_ok = false
			continue
		tower_collision_bodies += 1
		var tower_shape: CollisionShape3D
		for candidate in tower_body.get_children():
			if candidate is CollisionShape3D:
				tower_shape = candidate as CollisionShape3D
				break
		if tower_shape == null or tower_shape.disabled:
			tower_collision_geometry_ok = false
			continue
		tower_collision_shapes += 1
		var tower_box := tower_shape.shape as BoxShape3D
		tower_collision_geometry_ok = tower_collision_geometry_ok and tower_box != null
		if tower_box != null:
			tower_collision_geometry_ok = tower_collision_geometry_ok and tower_box.size.x > 0.0 and tower_box.size.y > 0.0 and tower_box.size.z > 0.0
	architecture_metrics["collision_bodies"] = tower_collision_bodies
	architecture_metrics["collision_shapes"] = tower_collision_shapes
	var tower_collision_coverage_ok := tower_collision_bodies == 16 and tower_collision_shapes == 16 and tower_collision_geometry_ok
	var variant_map: Dictionary = architecture_metrics["variants"]
	var variant_count := variant_map.size()
	var architecture_quality_ok := int(architecture_metrics["buildings"]) == 16
	architecture_quality_ok = architecture_quality_ok and tower_collision_coverage_ok
	architecture_quality_ok = architecture_quality_ok and variant_count == 4
	architecture_quality_ok = architecture_quality_ok and int(architecture_metrics["windows"]) >= 1400
	architecture_quality_ok = architecture_quality_ok and int(architecture_metrics["triangles"]) >= 120000
	architecture_quality_ok = architecture_quality_ok and int(architecture_metrics["surface_batches"]) >= 64
	architecture_quality_ok = architecture_quality_ok and int(architecture_metrics["lod_pairs"]) == 16
	architecture_quality_ok = architecture_quality_ok and int(architecture_metrics["lod_batches"]) >= 64
	architecture_quality_ok = architecture_quality_ok and int(architecture_metrics["lod_triangles"]) * 3 < int(architecture_metrics["triangles"])
	architecture_quality_ok = architecture_quality_ok and visible_blockout_towers == 0
	checks.append({"name": "world_clip_detailed_city_architecture_replaces_blockout", "passed": architecture_quality_ok, "metrics": architecture_metrics, "legacy_blockout_towers": visible_blockout_towers})
	print("CITY_ARCHITECTURE_REVIEW=%s|BUILDINGS=%d|VARIANTS=%d|FACADE_WINDOWS=%d|TRIANGLES=%d|SURFACE_BATCHES=%d|LOD_TRIANGLES=%d|LOD_BATCHES=%d|LOD_PAIRS=%d|BLOCKOUT_TOWERS=%d|TOWER_COLLIDERS=%d|TOWER_SHAPES=%d" % [
		"PASS" if architecture_quality_ok else "FAIL",
		int(architecture_metrics["buildings"]),
		variant_count,
		int(architecture_metrics["windows"]),
		int(architecture_metrics["triangles"]),
		int(architecture_metrics["surface_batches"]),
		int(architecture_metrics["lod_triangles"]),
		int(architecture_metrics["lod_batches"]),
		int(architecture_metrics["lod_pairs"]),
		visible_blockout_towers,
		tower_collision_bodies,
		tower_collision_shapes
	])
	if not map_was_visible:
		hub.call("toggle_map")
	var required := ["travel_to", "get_active_destination_id", "get_region_map_points", "get_navigation_text", "pulse_scan", "get_waypoint_save_data", "load_waypoint_save_data"]
	for method_name in required:
		if not travel.has_method(method_name):
			checks.append({"name": "world_clip_api_" + method_name, "passed": false})
			return _finish(checks, false)
	var original_id := str(travel.call("get_active_destination_id"))
	var original_save: Dictionary = travel.call("get_waypoint_save_data")
	var original_transform := hero.global_transform
	var original_velocity := hero.velocity
	var original_flying := bool(hero.get("flying"))
	var camera := hero.get_node_or_null("CameraPivot") as Node3D
	var original_camera := camera.rotation if camera != null else Vector3.ZERO
	var invalid_destination_ok := not bool(travel.call("travel_to", "unknown_destination"))
	invalid_destination_ok = invalid_destination_ok and str(travel.call("get_active_destination_id")) == original_id
	invalid_destination_ok = invalid_destination_ok and hero.global_transform.is_equal_approx(original_transform)
	invalid_destination_ok = invalid_destination_ok and hub.visible == (original_id == "meridian")
	checks.append({"name": "world_clip_invalid_destination_is_non_destructive", "passed": invalid_destination_ok})
	_emit_keyframe(keyframe_sequence, 4, "INVALID_DESTINATION_REJECTION")
	var london_build_start_usec := Time.get_ticks_usec()
	var london_ok := bool(travel.call("travel_to", "london"))
	var london_build_usec := Time.get_ticks_usec() - london_build_start_usec
	await tree.process_frame
	var london_points: Array = travel.call("get_region_map_points") if london_ok else []
	var deployment_ok := london_ok and str(travel.call("get_active_destination_id")) == "london" and not hub.visible
	checks.append({"name": "world_clip_london_deployment", "passed": deployment_ok})
	_emit_keyframe(keyframe_sequence, 5, "LONDON_REGIONAL_DEPLOYMENT")
	var london_region := travel.get_node_or_null("Region_london") as Node3D
	var london_region_instance_id: int = london_region.get_instance_id() if london_region != null else 0
	var london_collision_body := london_region.get_node_or_null("RegionalGroundCollision") as StaticBody3D if london_region != null else null
	var facade_instance := london_region.get_node_or_null("Region_FacadeWindows") as MultiMeshInstance3D if london_region != null else null
	var crosswalk_instance := london_region.get_node_or_null("RegionalCrosswalk_MultiMesh") as MultiMeshInstance3D if london_region != null else null
	var lane_instance := london_region.get_node_or_null("RegionalLaneDash_MultiMesh") as MultiMeshInstance3D if london_region != null else null
	var facade_count := facade_instance.multimesh.instance_count if facade_instance != null and facade_instance.multimesh != null else 0
	var crosswalk_count := crosswalk_instance.multimesh.instance_count if crosswalk_instance != null and crosswalk_instance.multimesh != null else 0
	var lane_count := lane_instance.multimesh.instance_count if lane_instance != null and lane_instance.multimesh != null else 0
	var facade_budget_ok := facade_count >= 120 and facade_count <= 360
	checks.append({"name": "world_clip_region_facade_windows_instanced_mobile_budget", "passed": facade_budget_ok, "instances": facade_count})
	var street_markings_ok := crosswalk_count >= 10 and lane_count >= 20
	checks.append({"name": "world_clip_region_street_markings_instanced", "passed": street_markings_ok, "crosswalk_stripes": crosswalk_count, "lane_dashes": lane_count})
	var landmark_beacon := london_region.get_node_or_null("RegionalLandmark_Beacon") as MeshInstance3D if london_region != null else null
	var landmark_light := london_region.get_node_or_null("RegionalLandmark_BeaconLight") as OmniLight3D if london_region != null else null
	var landmark_band := london_region.get_node_or_null("RegionalLandmark_Band_01") as MeshInstance3D if london_region != null else null
	var landmark_finish_ok := landmark_beacon != null and landmark_beacon.mesh != null and landmark_light != null and landmark_light.light_energy > 0.0 and landmark_band != null and landmark_band.mesh != null
	checks.append({"name": "world_clip_regional_landmark_beacon_lighting", "passed": landmark_finish_ok})
	var map_ok := london_points.size() == 3
	checks.append({"name": "world_clip_regional_map_catalog", "passed": map_ok})
	_emit_keyframe(keyframe_sequence, 6, "REGIONAL_MAP_AND_WAYPOINTS")
	if map_ok:
		var landmark: Dictionary = london_points[1]
		travel.call("set_waypoint", str(landmark.get("name", "")), landmark.get("position", Vector3.ZERO))
		var navigation := str(travel.call("get_navigation_text"))
		map_ok = navigation.contains(str(landmark.get("name", ""))) and navigation.contains("°") and navigation.contains("m")
		checks[checks.size() - 1]["passed"] = map_ok
	var discovered := int(travel.call("pulse_scan"))
	var scanned_points: Array = travel.call("get_region_map_points")
	var scan_ok := discovered >= 3 and bool(travel.call("is_scan_active"))
	for point_value in scanned_points:
		if point_value is Dictionary and not bool(point_value.get("discovered", false)):
			scan_ok = false
	checks.append({"name": "world_clip_pulse_scan_discovery", "passed": scan_ok})
	_emit_keyframe(keyframe_sequence, 7, "PULSE_SCAN_DISCOVERY")
	var scan_seconds := int(travel.call("get_scan_remaining_seconds")) if travel.has_method("get_scan_remaining_seconds") else -1
	var scan_feedback := str(travel.call("get_navigation_text"))
	var countdown_ok := scan_seconds == 12 and scan_feedback.contains("SCAN ACTIVE 12s")
	checks.append({"name": "world_clip_pulse_scan_countdown_feedback", "passed": countdown_ok, "remaining_seconds": scan_seconds})
	_emit_keyframe(keyframe_sequence, 8, "PULSE_SCAN_COUNTDOWN_FEEDBACK")
	var saved: Dictionary = travel.call("get_waypoint_save_data")
	var regions: Variant = saved.get("regions", {})
	var london_state: Dictionary = regions.get("london", {}) if regions is Dictionary else {}
	var discovered_ids: Variant = london_state.get("discovered_ids", [])
	var save_ok: bool = str(london_state.get("name", "")).length() > 0 and discovered_ids is Array and discovered_ids.size() >= 3
	var tokyo_ok := bool(travel.call("travel_to", "tokyo"))
	await tree.process_frame
	var tokyo_points: Array = travel.call("get_region_map_points") if tokyo_ok else []
	var isolation_ok := tokyo_ok and str(travel.call("get_navigation_text")).contains("NO WAYPOINT")
	for point_value in tokyo_points:
		if point_value is Dictionary and bool(point_value.get("discovered", false)):
			isolation_ok = false
	var region_cache_value: Variant = travel.get("_region_cache")
	var london_deactivated := london_region != null and not london_region.visible and london_collision_body != null
	london_deactivated = london_deactivated and london_collision_body.collision_layer == 0 and london_collision_body.collision_mask == 0
	var region_cache_budget_ok: bool = region_cache_value is Dictionary and region_cache_value.size() == 2
	checks.append({"name": "world_clip_region_cache_lru_budget_and_collision_disable", "passed": london_deactivated and region_cache_budget_ok, "cached_regions": region_cache_value.size() if region_cache_value is Dictionary else -1})
	checks.append({"name": "world_clip_country_state_isolation", "passed": save_ok and isolation_ok})
	_emit_keyframe(keyframe_sequence, 9, "COUNTRY_STATE_ISOLATION_AND_LRU_COLLISION_DISABLE")
	var london_reuse_start_usec := Time.get_ticks_usec()
	var return_ok := bool(travel.call("travel_to", "london"))
	var london_reuse_usec := Time.get_ticks_usec() - london_reuse_start_usec
	await tree.process_frame
	var cached_london_region := travel.get_node_or_null("Region_london") as Node3D
	var london_reuse_ok := cached_london_region != null and cached_london_region.get_instance_id() == london_region_instance_id
	london_reuse_ok = london_reuse_ok and cached_london_region.visible and london_collision_body != null
	london_reuse_ok = london_reuse_ok and london_collision_body.collision_layer == 1 and london_collision_body.collision_mask == 1
	checks.append({"name": "world_clip_region_cache_reuses_scene_and_restores_collision", "passed": london_reuse_ok, "first_build_usec": london_build_usec, "cache_reuse_usec": london_reuse_usec})
	print("WORLD_REGION_CACHE_TIMING_US|FIRST_BUILD=%d|CACHE_REUSE=%d" % [london_build_usec, london_reuse_usec])
	var restored_nav := str(travel.call("get_navigation_text"))
	var restored_points: Array = travel.call("get_region_map_points")
	var restore_ok := return_ok and restored_nav.contains(str(london_state.get("name", "")))
	for point_value in restored_points:
		if point_value is Dictionary and not bool(point_value.get("discovered", false)):
			restore_ok = false
	checks.append({"name": "world_clip_region_state_round_trip", "passed": restore_ok})
	_emit_keyframe(keyframe_sequence, 10, "REGION_STATE_ROUND_TRIP_AND_CACHED_SCENE_REUSE")
	var returned_home := bool(travel.call("travel_to", original_id))
	await tree.process_frame
	if returned_home:
		travel.call("load_waypoint_save_data", original_save)
	hero.global_transform = original_transform
	hero.velocity = original_velocity
	hero.set("flying", original_flying)
	if camera != null:
		camera.rotation = original_camera
	var restored_world := returned_home and str(travel.call("get_active_destination_id")) == original_id and hub.visible == (original_id == "meridian")
	checks.append({"name": "world_clip_original_scene_restored", "passed": restored_world})
	hero.global_position = Vector3.ZERO
	var original_scan_time := float(hub.get("scan_time"))
	var original_map_visible := bool(hub.get("map_visible"))
	var district_scan_count := int(hub.call("pulse_scan"))
	var district_status: Dictionary = hub.call("get_district_status")
	var district_map_label := map_label
	var district_scan_valid := district_scan_count > 0 and float(hub.get("scan_time")) >= 12.0
	district_scan_valid = district_scan_valid and int(district_status.get("discovered", 0)) >= district_scan_count
	district_scan_valid = district_scan_valid and district_map_label != null and district_map_label.text.contains("PULSE SCAN: ACTIVE")
	hero.global_transform = original_transform
	hero.velocity = original_velocity
	hub.set("map_visible", true)
	hub.set("scan_time", 0.05)
	hub.call("_process", 0.1)
	var scan_expiry_ok := float(hub.get("scan_time")) == 0.0 and district_map_label != null and district_map_label.text.contains("PULSE SCAN: READY")
	hub.set("scan_time", original_scan_time)
	hub.set("map_visible", original_map_visible)
	checks.append({"name": "world_clip_pulse_scan_expiry_returns_ready", "passed": scan_expiry_ok})
	_emit_keyframe(keyframe_sequence, 11, "PULSE_SCAN_TIMER_EXPIRES_TO_READY")
	print("WORLD_CLIP_MERIDIAN_SCAN_UI_CHECK=%s" % ("PASS" if district_scan_valid else "FAIL"))
	checks.append({"name": "world_clip_meridian_scan_ui_feedback", "passed": district_scan_valid})
	_emit_keyframe(keyframe_sequence, 12, "MERIDIAN_LOCAL_PULSE_SCAN_FEEDBACK")

	var active_camera := tree.root.get_camera_3d()
	var camera_fov := active_camera.fov if active_camera != null else -1.0
	var camera_frame_ok := active_camera != null and camera_fov >= 55.0 and camera_fov <= 90.0
	checks.append({"name": "world_clip_regional_camera_fov_safe_frame", "passed": camera_frame_ok, "fov": camera_fov})
	_emit_keyframe(keyframe_sequence, 13, "REGIONAL_CAMERA_FOV_SAFE_FRAME")

	var country_hub_ids: Array[String] = ["new_york", "london", "tokyo", "paris", "sydney"]
	var expected_countries := {
		"new_york": "New York, USA",
		"london": "London, UK",
		"tokyo": "Tokyo, Japan",
		"paris": "Paris, France",
		"sydney": "Sydney, Australia"
	}
	for index in range(country_hub_ids.size()):
		var region_id := country_hub_ids[index]
		var deployed := bool(travel.call("travel_to", region_id))
		await tree.process_frame
		var region_data: Dictionary = travel.call("get_active_destination_data") if deployed else {}
		var region_points: Array = travel.call("get_region_map_points") if deployed else []
		var region_origin: Vector3 = region_data.get("origin", Vector3.ZERO)
		var region_valid := deployed and str(region_data.get("id", "")) == region_id
		region_valid = region_valid and str(region_data.get("country", "")) == str(expected_countries.get(region_id, ""))
		region_valid = region_valid and not str(region_data.get("landmark", "")).is_empty() and region_points.size() == 3
		var seen_point_ids: Dictionary = {}
		for point_value in region_points:
			if not point_value is Dictionary:
				region_valid = false
				continue
			var point: Dictionary = point_value
			var point_id := str(point.get("id", ""))
			if point_id.is_empty() or seen_point_ids.has(point_id):
				region_valid = false
			else:
				seen_point_ids[point_id] = true
			var position_value: Variant = point.get("position", null)
			if not position_value is Vector3:
				region_valid = false
			else:
				var map_position: Vector3 = position_value
				region_valid = region_valid and map_position.distance_to(region_origin) <= 60.0
		checks.append({"name": "world_clip_country_hub_" + region_id + "_map_integrity", "passed": region_valid, "map_points": region_points.size()})
		_emit_keyframe(keyframe_sequence, 14 + index, "COUNTRY_HUB_%s_MAP_AND_WAYPOINTS" % region_id.to_upper())

	var sweep_return_ok := bool(travel.call("travel_to", original_id))
	await tree.process_frame
	if sweep_return_ok:
		travel.call("load_waypoint_save_data", original_save)
	hero.global_transform = original_transform
	hero.velocity = original_velocity
	hero.set("flying", original_flying)
	if camera != null:
		camera.rotation = original_camera
	sweep_return_ok = sweep_return_ok and str(travel.call("get_active_destination_id")) == original_id
	sweep_return_ok = sweep_return_ok and hub.visible == (original_id == "meridian")
	sweep_return_ok = sweep_return_ok and hero.global_transform.is_equal_approx(original_transform)
	checks.append({"name": "world_clip_country_hub_sweep_restores_original_scene", "passed": sweep_return_ok})
	_emit_keyframe(keyframe_sequence, 19, "COUNTRY_HUB_SWEEP_RESTORES_ORIGINAL_SCENE")

	var keyframe_order_ok := keyframe_sequence.size() == 20
	for expected_id in range(keyframe_sequence.size()):
		keyframe_order_ok = keyframe_order_ok and keyframe_sequence[expected_id] == expected_id
	checks.append({"name": "world_clip_keyframe_sequence_order", "passed": keyframe_order_ok, "sequence": keyframe_sequence})
	var passed := restored_world and district_scan_valid and sweep_return_ok
	for check in checks:
		passed = passed and bool(check.get("passed", false))
	return _finish(checks, passed)

static func _emit_keyframe(sequence: Array[int], frame_id: int, label: String) -> void:
	sequence.append(frame_id)
	print("WORLD_CLIP_KEYFRAME=%02d|%s" % [frame_id, label])

static func _finish(checks: Array[Dictionary], passed: bool) -> Dictionary:
	print("WORLD_CLIP_ASSERTIONS=%s|COUNT=%d" % ["PASS" if passed else "FAIL", checks.size()])
	if not passed:
		push_error("Regional navigation clip failed one or more deterministic checks.")
	return {"passed": passed, "checks": checks}
