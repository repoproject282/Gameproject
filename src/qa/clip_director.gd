extends Node
## Deterministic, test-only traversal and campaign boss choreography for CI clips.
## Activated only with --capture-clip-a or --capture-boss-clip.

const MOVEMENT_MIN_METERS := 1.0
const ControllerFeedback = preload("res://scripts/controller_feedback.gd")
const SaveManager = preload("res://scripts/save_manager.gd")
const TrainingTargetScript = preload("res://scripts/training_target.gd")
var elapsed := 0.0
var hero: CharacterBody3D
var start_position := Vector3.ZERO
var started := false
var finished := false
var capture_mode := "traversal"
var boss_manager: Node
var campaign: Node
var boss: CharacterBody3D
var campaign_state_before_capture: Dictionary = {}
var boss_damage_phase := 1
var boss_phase_one_verified := false
var boss_phase_two_verified := false
var boss_phase_three_verified := false
var boss_telegraph_started := false
var boss_telegraph_verified := false
var ui_hud: Node
var ui_clip_ready := false
var ui_clip_keyframe := 0
var all_category_views_valid: bool = true
var skin_vault_capture_valid: bool = false
var live_output_verified: bool = false
var skin_zoom_verified: bool = false
var skin_pinch_verified: bool = false
var skin_orbit_pause_verified: bool = false
var skin_unlock_progress_verified: bool = false
var skin_catalog_filters_verified: bool = false
var skin_catalog_search_verified: bool = false
var skill_point_reward_verified: bool = false
var zero_point_guidance_verified: bool = false
var skin_studio_stage_verified: bool = false
var skill_tree_prerequisites_verified: bool = false
var progression_input_targets_verified: bool = false
var controller_clip_elapsed := 0.0
var controller_clip_keyframe := 0
var controller_clip_feedback: Node
var controller_clip_label: Label
var controller_disconnect_match_verified := false
var controller_other_pad_preserved_verified := false
var controller_invalid_pad_ignored_verified := false
var controller_stop_clears_state_verified := false
var save_clip_elapsed := 0.0
var save_clip_keyframe := 0
var save_clip_path := ""
var save_clip_label: Label
var save_clip_round_trip_verified := false
var save_clip_backup_rotation_verified := false
var save_clip_backup_recovery_verified := false
var save_clip_temp_cleanup_verified := false
var flight_clip_elapsed := 0.0
var flight_clip_keyframe := 0
var flight_clip_base_fov := 76.0
var flight_clip_boost_fov := 76.0
var flight_clip_boost_speed := 0.0
var flight_clip_lift_verified := false
var flight_clip_entry_verified := false
var flight_clip_boost_verified := false
var flight_clip_camera_verified := false
var flight_clip_pose_verified := false
var flight_clip_hud_verified := false
var flight_clip_momentum_verified := false
var flight_clip_camera_recovery_verified := false
var flight_clip_dive_start_vertical_speed := 0.0
var flight_clip_dive_start_speed := 0.0
var flight_clip_dive_thrust_verified := false
var flight_clip_dive_speed_verified := false
var flight_clip_dive_pose_verified := false
var flight_clip_dive_camera_verified := false
var flight_clip_dive_hud_verified := false
var flight_clip_dive_vertical_speed := 0.0
var flight_clip_dive_recovery_verified := false
var combat_clip_system: Node
var combat_clip_target: CharacterBody3D
var combat_clip_elapsed := 0.0
var combat_clip_step := 0
var combat_clip_hero_position := Vector3.ZERO
var combat_clip_hero_rotation := Vector3.ZERO
var combat_clip_hero_velocity := Vector3.ZERO
var combat_clip_hero_flying := false
var combat_clip_hero_physics_enabled := true
var combat_clip_state_before: Dictionary = {}
var combat_clip_skin_system: Node
var combat_clip_skin_actions_before := 0
var combat_clip_light_one_verified := false
var combat_clip_light_two_verified := false
var combat_clip_launcher_verified := false
var combat_clip_juggle_verified := false
var combat_clip_dash_verified := false
var combat_clip_damage_verified := false
var combat_clip_camera_verified := false
var combat_clip_visual_readability_verified := false
var combat_clip_slam_start_verified := false
var combat_clip_slam_charge_cancel_verified := false
var combat_clip_slam_damage_verified := false
var combat_clip_slam_crater_verified := false
var combat_clip_landing_bounce_verified := false
var combat_clip_crater_count_before := 0
var combat_clip_spawned_crater: Node3D
var visuals_clip_previous_timer := 0.0
var visuals_clip_previous_strength := 0.0
var visuals_clip_start_verified := false
var visuals_clip_damage_silhouette_verified := false
var visuals_clip_decay_verified := false
var visuals_clip_decay_silhouette_verified := false
var visuals_clip_clear_verified := false
var world_clip_travel: Node
var world_clip_hud: Node
var world_clip_home_hub: Node3D
var world_clip_map_panel: PanelContainer
var world_clip_map_list: VBoxContainer
var world_clip_label: Label
var world_clip_campaign: Node
var world_clip_campaign_callback := Callable()
var world_clip_campaign_callback_disconnected := false
var world_clip_original_destination_id := ""
var world_clip_original_map_state: Dictionary = {}
var world_clip_original_transform := Transform3D.IDENTITY
var world_clip_original_velocity := Vector3.ZERO
var world_clip_original_flying := false
var world_clip_original_camera_rotation := Vector3.ZERO
var world_clip_original_panel_visible := false
var world_clip_passed_checks := 0
var world_clip_total_checks := 0

func _ready() -> void:
	if not _verify_boot_camera_and_hud():
		push_error("Clip capture blocked: the main scene camera or visible TouchHUD is missing.")
		return
	var user_args := OS.get_cmdline_user_args()
	if user_args.has("--capture-world-clip"):
		capture_mode = "world"
		_begin_world_clip()
		return
	if user_args.has("--capture-visuals-clip"):
		capture_mode = "visuals"
		_begin_visuals_clip()
		return
	if user_args.has("--capture-combat-clip"):
		capture_mode = "combat"
		_begin_combat_clip()
		return
	if user_args.has("--capture-save-clip"):
		capture_mode = "save"
		_begin_save_clip()
		return
	if user_args.has("--capture-flight-clip"):
		capture_mode = "flight"
		_begin_flight_clip()
		return
	if user_args.has("--capture-controller-clip"):
		capture_mode = "controller"
		_begin_controller_clip()
		return
	if user_args.has("--capture-ui-clip"):
		capture_mode = "ui"
		_begin_ui_clip()
		return
	if user_args.has("--capture-boss-clip"):
		capture_mode = "boss"
		_begin_boss_clip()
		return
	hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null:
		push_error("Clip A director could not find the player node.")
		return
	hero.set_physics_process(true)
	start_position = hero.global_position
	print("CLIP_A_START_POSITION=%s" % [start_position])

func _verify_boot_camera_and_hud() -> bool:
	var active_camera := get_viewport().get_camera_3d()
	var touch_hud := get_tree().get_first_node_in_group("game_hud") as CanvasLayer
	var valid := active_camera != null and active_camera.current and touch_hud != null and touch_hud.is_inside_tree() and touch_hud.visible
	var campaign_director := get_tree().get_first_node_in_group("campaign_director")
	var campaign_hud_connected := campaign_director != null and campaign_director.has_signal("cutscene_started") and touch_hud != null and touch_hud.has_method("_on_campaign_cutscene_started") and campaign_director.is_connected("cutscene_started", Callable(touch_hud, "_on_campaign_cutscene_started"))
	var clip_hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var visible_hero_mesh_count := 0
	if clip_hero != null:
		for mesh_node in clip_hero.find_children("*", "MeshInstance3D", true, false):
			var hero_mesh := mesh_node as MeshInstance3D
			if hero_mesh != null and hero_mesh.mesh != null and hero_mesh.is_visible_in_tree():
				visible_hero_mesh_count += 1
	var hero_visual_root := clip_hero.get_node_or_null("HeroVisualRoot") as Node3D if clip_hero != null else null
	var hero_bank_limit := float(clip_hero.get("maximum_bank_angle")) if clip_hero != null else 0.48
	var hero_pitch := absf(hero_visual_root.rotation.x) if hero_visual_root != null else 999.0
	var hero_roll := absf(hero_visual_root.rotation.z) if hero_visual_root != null else 999.0
	var hero_pose_visibility_verified := clip_hero != null and clip_hero.is_inside_tree() and visible_hero_mesh_count >= 18
	var hero_pose_envelope_verified := hero_visual_root != null and hero_visual_root.is_visible_in_tree() and hero_pitch <= 0.34 and hero_roll <= hero_bank_limit + 0.08
	var camera_framing_verified := false
	var hero_safe_frame_verified := false
	if active_camera != null and clip_hero != null:
		var camera_distance := active_camera.global_position.distance_to(clip_hero.global_position)
		var framed_target := clip_hero.global_position + Vector3.UP
		var target_screen_position := active_camera.unproject_position(framed_target)
		var viewport_rect := get_viewport().get_visible_rect()
		var safe_frame_origin := viewport_rect.position + Vector2(viewport_rect.size.x * 0.08, viewport_rect.size.y * 0.08)
		var safe_frame_size := Vector2(viewport_rect.size.x * 0.84, viewport_rect.size.y * 0.84)
		var safe_frame := Rect2(safe_frame_origin, safe_frame_size)
		hero_safe_frame_verified = not active_camera.is_position_behind(framed_target) and safe_frame.has_point(target_screen_position)
		camera_framing_verified = active_camera.fov >= 65.0 and active_camera.fov <= 95.0 and camera_distance >= 1.5 and camera_distance <= 25.0 and hero_safe_frame_verified
	print("BOOT_CLIP_MAIN_CAMERA_HUD_CHECK=%s" % ["PASS" if valid else "FAIL"])
	print("BOOT_CLIP_CAMPAIGN_HUD_SIGNAL_CHECK=%s" % ["PASS" if campaign_hud_connected else "FAIL"])
	print("CLIP_CAMERA_FRAMING_CHECK=%s" % ["PASS" if camera_framing_verified else "FAIL"])
	print("CLIP_HERO_SAFE_FRAME_CHECK=%s" % ["PASS" if hero_safe_frame_verified else "FAIL"])
	print("CLIP_HERO_SILHOUETTE_CHECK=%s|VISIBLE_MESHES=%d" % ["PASS" if hero_pose_visibility_verified else "FAIL", visible_hero_mesh_count])
	print("CLIP_POSE_ENVELOPE_CHECK=%s|PITCH=%.3f|ROLL=%.3f" % ["PASS" if hero_pose_envelope_verified else "FAIL", hero_pitch, hero_roll])
	return valid and campaign_hud_connected and camera_framing_verified and hero_pose_visibility_verified and hero_pose_envelope_verified


func _begin_world_clip() -> void:
	await get_tree().process_frame
	hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	world_clip_travel = get_tree().get_first_node_in_group("global_travel_system")
	world_clip_hud = get_tree().get_first_node_in_group("game_hud")
	world_clip_home_hub = get_tree().get_first_node_in_group("city_world") as Node3D
	if hero == null or world_clip_travel == null or world_clip_hud == null or world_clip_home_hub == null:
		push_error("World clip requires the live hero, global travel system, city hub and HUD.")
		await _finish_world_clip(false)
		return
	if not world_clip_travel.has_method("travel_to") or not world_clip_travel.has_method("get_region_map_points") or not world_clip_travel.has_method("get_waypoint_save_data") or not world_clip_travel.has_method("load_waypoint_save_data"):
		push_error("World clip is missing regional travel, map or navigation save APIs.")
		await _finish_world_clip(false)
		return

	world_clip_original_destination_id = str(world_clip_travel.call("get_active_destination_id"))
	world_clip_original_map_state = world_clip_travel.call("get_waypoint_save_data")
	world_clip_original_transform = hero.global_transform
	world_clip_original_velocity = hero.velocity
	world_clip_original_flying = bool(hero.get("flying"))
	var camera_pivot := hero.get_node_or_null("CameraPivot") as Node3D
	world_clip_original_camera_rotation = camera_pivot.rotation if camera_pivot != null else Vector3.ZERO
	world_clip_map_panel = world_clip_hud.get("regional_map_panel") as PanelContainer
	world_clip_original_panel_visible = world_clip_map_panel.visible if world_clip_map_panel != null else false

	world_clip_campaign = get_tree().get_first_node_in_group("campaign_director")
	if world_clip_campaign != null and world_clip_campaign.has_method("_on_destination_arrived") and world_clip_travel.has_signal("destination_arrived"):
		world_clip_campaign_callback = Callable(world_clip_campaign, "_on_destination_arrived")
		if world_clip_travel.is_connected("destination_arrived", world_clip_campaign_callback):
			world_clip_travel.disconnect("destination_arrived", world_clip_campaign_callback)
			world_clip_campaign_callback_disconnected = true

	var overlay := CanvasLayer.new()
	overlay.name = "WorldQAOverlay"
	overlay.layer = 9
	add_child(overlay)
	world_clip_label = Label.new()
	world_clip_label.name = "WorldQAStatus"
	world_clip_label.position = Vector2(28.0, 34.0)
	world_clip_label.add_theme_font_size_override("font_size", 24)
	world_clip_label.add_theme_color_override("font_color", Color(0.34, 0.91, 1.0))
	world_clip_label.text = "WORLD QA | REGIONAL TRAVEL • MAP • COMPASS"
	overlay.add_child(world_clip_label)

	# Start from a clean temporary navigation profile; the original is restored at the end.
	world_clip_travel.call("load_waypoint_save_data", {})
	_record_world_clip_check(
		"unknown_destination_rejected",
		not bool(world_clip_travel.call("travel_to", "qa_unknown_region")) and str(world_clip_travel.call("get_active_destination_id")) == world_clip_original_destination_id,
		"Unknown destination IDs cannot change the active region"
	)
	var reached_london: bool = world_clip_travel.call("travel_to", "london")
	await get_tree().process_frame
	var london_points: Array = world_clip_travel.call("get_region_map_points") if reached_london else []
	var london_active := reached_london and str(world_clip_travel.call("get_active_destination_id")) == "london" and not world_clip_home_hub.visible
	_record_world_clip_check("london_region_activation", london_active, "London loads as a separate region while the Meridian hub is suspended")
	_record_world_clip_check("regional_map_catalog", london_points.size() == 3, "Regional map exposes arrival, landmark and boulevard waypoints")
	print("WORLD_CLIP_KEYFRAME=01|LONDON_REGION_DEPLOYMENT")
	world_clip_label.text = "WORLD QA | 01  LONDON REGION DEPLOYMENT"
	await get_tree().create_timer(0.45).timeout

	if world_clip_map_panel != null and world_clip_hud.has_method("_toggle_map"):
		world_clip_map_panel.visible = false
		world_clip_hud.call("_toggle_map")
	await get_tree().process_frame
	world_clip_map_list = world_clip_hud.get("regional_map_list") as VBoxContainer
	var map_button_count := world_clip_map_list.get_child_count() if world_clip_map_list != null else 0
	var map_ui_open := world_clip_map_panel != null and world_clip_map_panel.visible and map_button_count >= 3
	_record_world_clip_check("regional_map_ui_open", map_ui_open, "MAP displays three live regional waypoint buttons")
	var waypoint_button := world_clip_map_list.get_child(1) as Button if world_clip_map_list != null and world_clip_map_list.get_child_count() > 1 else null
	if waypoint_button != null:
		waypoint_button.emit_signal("pressed")
	var landmark_name := str(london_points[1].get("name", "Regional Landmark")) if london_points.size() > 1 else ""
	var compass_text := str(world_clip_travel.call("get_navigation_text"))
	var compass_valid := waypoint_button != null and not landmark_name.is_empty() and compass_text.contains(landmark_name) and compass_text.contains("°") and compass_text.contains("m")
	_record_world_clip_check("regional_waypoint_compass", compass_valid, "Selecting the landmark updates the compass bearing and distance")
	print("WORLD_CLIP_KEYFRAME=02|MAP_WAYPOINT_AND_COMPASS")
	world_clip_label.text = "WORLD QA | 02  MAP WAYPOINT • COMPASS"
	await get_tree().create_timer(0.45).timeout

	if world_clip_hud.has_method("_pulse_scan"):
		world_clip_hud.call("_pulse_scan")
	await get_tree().process_frame
	var points_after_scan: Array = world_clip_travel.call("get_region_map_points")
	var discovered_count := 0
	for point_value in points_after_scan:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			discovered_count += 1
	var scan_valid := world_clip_hud.has_method("_pulse_scan") and discovered_count >= 3 and discovered_count == points_after_scan.size() and bool(world_clip_travel.call("is_scan_active"))
	_record_world_clip_check("regional_pulse_discovery", scan_valid, "HUD pulse reveals all nearby sites and starts the timed scan window")
	if world_clip_hud.has_method("_refresh_regional_map_ui"):
		world_clip_hud.call("_refresh_regional_map_ui")
	await get_tree().process_frame
	world_clip_map_list = world_clip_hud.get("regional_map_list") as VBoxContainer
	var found_label_count := 0
	if world_clip_map_list != null:
		for child in world_clip_map_list.get_children():
			if child is Button and child.text.contains("FOUND"):
				found_label_count += 1
	_record_world_clip_check("regional_map_found_labels", found_label_count >= 3, "Map waypoint labels change from UNSCANNED to FOUND after pulse")
	print("WORLD_CLIP_KEYFRAME=03|REGIONAL_PULSE_SCAN_DISCOVERY")
	world_clip_label.text = "WORLD QA | 03  REGIONAL PULSE • SITES FOUND"
	await get_tree().create_timer(0.45).timeout

	var serialized_state: Dictionary = world_clip_travel.call("get_waypoint_save_data")
	var saved_regions_value: Variant = serialized_state.get("regions", {})
	var saved_london: Dictionary = {}
	if typeof(saved_regions_value) == TYPE_DICTIONARY:
		var saved_regions: Dictionary = saved_regions_value
		var london_state_value: Variant = saved_regions.get("london", {})
		if typeof(london_state_value) == TYPE_DICTIONARY:
			saved_london = london_state_value
	var saved_discovered_ids: Variant = saved_london.get("discovered_ids", [])
	var serialized_valid: bool = str(saved_london.get("name", "")) == landmark_name and typeof(saved_discovered_ids) == TYPE_ARRAY and saved_discovered_ids.size() >= 3
	_record_world_clip_check("regional_profile_serialization", serialized_valid, "Region profile stores the active landmark waypoint and discovered site IDs")

	var reached_tokyo: bool = world_clip_travel.call("travel_to", "tokyo")
	await get_tree().process_frame
	var tokyo_points: Array = world_clip_travel.call("get_region_map_points") if reached_tokyo else []
	var tokyo_discovered := 0
	for point_value in tokyo_points:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			tokyo_discovered += 1
	var tokyo_navigation := str(world_clip_travel.call("get_navigation_text"))
	var isolation_valid := reached_tokyo and tokyo_discovered == 0 and tokyo_navigation.contains("NO WAYPOINT")
	_record_world_clip_check("regional_country_isolation", isolation_valid, "Tokyo does not inherit London's waypoints or discoveries")
	print("WORLD_CLIP_KEYFRAME=04|TOKYO_COUNTRY_ISOLATION")
	world_clip_label.text = "WORLD QA | 04  TOKYO • COUNTRY STATE ISOLATION"
	await get_tree().create_timer(0.45).timeout

	var returned_london: bool = world_clip_travel.call("travel_to", "london")
	await get_tree().process_frame
	var restored_points: Array = world_clip_travel.call("get_region_map_points") if returned_london else []
	var restored_discoveries := 0
	for point_value in restored_points:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			restored_discoveries += 1
	var restored_navigation := str(world_clip_travel.call("get_navigation_text"))
	var region_restore_valid := returned_london and restored_discoveries >= 3 and restored_navigation.contains(landmark_name)
	_record_world_clip_check("regional_return_restores_progress", region_restore_valid, "Returning to London restores its own compass target and discoveries")
	world_clip_travel.call("load_waypoint_save_data", {})
	var cleared_navigation := str(world_clip_travel.call("get_navigation_text"))
	world_clip_travel.call("load_waypoint_save_data", serialized_state)
	var reloaded_navigation := str(world_clip_travel.call("get_navigation_text"))
	var reloaded_points: Array = world_clip_travel.call("get_region_map_points")
	var reloaded_discoveries := 0
	for point_value in reloaded_points:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			reloaded_discoveries += 1
	var round_trip_valid := cleared_navigation.contains("NO WAYPOINT") and reloaded_navigation.contains(landmark_name) and reloaded_discoveries >= 3
	_record_world_clip_check("regional_profile_round_trip", round_trip_valid, "Waypoint and discovered landmarks survive navigation save-data reload")
	print("WORLD_CLIP_KEYFRAME=05|RETURN_AND_PROFILE_ROUND_TRIP")
	world_clip_label.text = "WORLD QA | 05  RETURN • SAVE PROFILE ROUND-TRIP"
	await get_tree().create_timer(0.45).timeout
	await _finish_world_clip(true)

func _record_world_clip_check(check_name: String, passed: bool, detail: String) -> void:
	world_clip_total_checks += 1
	if passed:
		world_clip_passed_checks += 1
	print("WORLD_CLIP_CHECK=%s|%s|%s" % ["PASS" if passed else "FAIL", check_name, detail])

func _finish_world_clip(passed_override: bool = true) -> void:
	if finished:
		return
	var original_world_restored := false
	if world_clip_travel != null and is_instance_valid(world_clip_travel) and not world_clip_original_destination_id.is_empty():
		original_world_restored = bool(world_clip_travel.call("travel_to", world_clip_original_destination_id))
		await get_tree().process_frame
		if original_world_restored:
			world_clip_travel.call("load_waypoint_save_data", world_clip_original_map_state)
		if hero != null and is_instance_valid(hero):
			hero.global_transform = world_clip_original_transform
			hero.velocity = world_clip_original_velocity
			hero.set("flying", world_clip_original_flying)
			var camera_pivot := hero.get_node_or_null("CameraPivot") as Node3D
			if camera_pivot != null:
				camera_pivot.rotation = world_clip_original_camera_rotation
		if world_clip_map_panel != null and is_instance_valid(world_clip_map_panel):
			world_clip_map_panel.visible = world_clip_original_panel_visible
		if world_clip_campaign_callback_disconnected and is_instance_valid(world_clip_campaign):
			await get_tree().process_frame
			await get_tree().process_frame
			if not world_clip_travel.is_connected("destination_arrived", world_clip_campaign_callback):
				world_clip_travel.connect("destination_arrived", world_clip_campaign_callback)
		_record_world_clip_check(
			"original_world_restored",
			original_world_restored and str(world_clip_travel.call("get_active_destination_id")) == world_clip_original_destination_id and world_clip_home_hub.visible == (world_clip_original_destination_id == "meridian"),
			"Capture restores the original destination, hub visibility, hero transform and navigation profile"
		)
	else:
		passed_override = false
	finished = true
	var passed := passed_override and world_clip_total_checks == 12 and world_clip_passed_checks == world_clip_total_checks
	print("WORLD_CLIP_ASSERTIONS=%s|COUNT=%d|PASSED=%d" % ["PASS" if passed else "FAIL", world_clip_total_checks, world_clip_passed_checks])
	print("WORLD_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	if world_clip_label != null and is_instance_valid(world_clip_label):
		world_clip_label.text = "WORLD QA | %s  •  %d/%d CHECKS" % ["PASS" if passed else "FAIL", world_clip_passed_checks, world_clip_total_checks]
	if not passed:
		push_error("World clip failed regional travel, map, compass, discovery or state-restoration checks.")
	await get_tree().create_timer(0.35).timeout
	if world_clip_label != null and is_instance_valid(world_clip_label):
		var overlay := world_clip_label.get_parent()
		if overlay != null:
			overlay.queue_free()

func _begin_flight_clip() -> void:
	await get_tree().process_frame
	hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null or not hero.has_method("get_flight_telemetry") or not hero.has_method("get_hud_status"):
		push_error("Flight clip requires the live hero flight telemetry and HUD APIs.")
		_finish_flight_clip(false)
		return
	hero.set_physics_process(true)
	start_position = hero.global_position
	var hero_camera := hero.get_node_or_null("CameraPivot/Camera3D") as Camera3D
	flight_clip_base_fov = hero_camera.fov if hero_camera != null else 76.0
	var flight_canvas := CanvasLayer.new()
	flight_canvas.name = "FlightQAOverlay"
	flight_canvas.layer = 8
	add_child(flight_canvas)
	var flight_label := Label.new()
	flight_label.name = "FlightQAStatus"
	flight_label.position = Vector2(28.0, 34.0)
	flight_label.add_theme_font_size_override("font_size", 24)
	flight_label.add_theme_color_override("font_color", Color(0.34, 0.91, 1.0))
	flight_label.text = "FLIGHT QA | TAKE-OFF • BOOST • MOMENTUM"
	flight_canvas.add_child(flight_label)
	if not bool(hero.get("flying")):
		Input.action_press("flight_toggle")
	Input.action_release("boost")
	Input.action_press("move_forward")
	print("FLIGHT_CLIP_CHOREOGRAPHY_STARTED")

func _read_flight_telemetry() -> Dictionary:
	if hero == null or not is_instance_valid(hero) or not hero.has_method("get_flight_telemetry"):
		return {}
	var value: Variant = hero.call("get_flight_telemetry")
	return value if typeof(value) == TYPE_DICTIONARY else {}

func _process_flight_clip(delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		_finish_flight_clip(false)
		return
	flight_clip_elapsed += delta
	if flight_clip_elapsed >= 0.12 and flight_clip_keyframe < 1:
		Input.action_release("flight_toggle")
		var entry_data := _read_flight_telemetry()
		flight_clip_entry_verified = bool(entry_data.get("flying", false))
		flight_clip_keyframe = 1
		print("FLIGHT_CLIP_KEYFRAME=01|TAKEOFF_AND_HERO_FLIGHT_POSE")
		print("CLIP_A_FLIGHT_ENABLE_CHECK=%s" % ["PASS" if flight_clip_entry_verified else "FAIL"])
		if not flight_clip_entry_verified:
			_finish_flight_clip(false)
			return
	if flight_clip_elapsed >= 0.32 and flight_clip_keyframe < 2:
		Input.action_press("boost")
		flight_clip_keyframe = 2
		print("FLIGHT_CLIP_KEYFRAME=02|BOOST_ACCELERATION_AND_CAMERA_WIDEN")
	if flight_clip_elapsed >= 1.18 and flight_clip_keyframe < 3:
		var boost_data := _read_flight_telemetry()
		flight_clip_boost_speed = float(boost_data.get("speed", 0.0))
		flight_clip_boost_fov = float(boost_data.get("camera_fov", 0.0))
		flight_clip_boost_verified = bool(boost_data.get("flying", false)) and bool(boost_data.get("boosting", false)) and flight_clip_boost_speed >= 8.0
		flight_clip_camera_verified = flight_clip_boost_fov > flight_clip_base_fov + 0.8 and flight_clip_boost_fov <= 95.0
		var lift_speed := maxf(float(hero.get("flight_speed")), 0.01)
		var lift_gravity := float(hero.get("gravity"))
		var lift_ratio := float(hero.get("flight_lift_ratio"))
		var expected_lift := lift_gravity * lift_ratio * clampf(flight_clip_boost_speed / lift_speed, 0.0, 1.5)
		var observed_lift := float(boost_data.get("lift_force", -1.0))
		flight_clip_lift_verified = bool(boost_data.get("flying", false)) and is_finite(observed_lift) and absf(observed_lift - expected_lift) <= 0.25
		var bank_limit := float(hero.get("maximum_bank_angle"))
		flight_clip_pose_verified = bool(boost_data.get("pose_visible", false)) and absf(float(boost_data.get("pose_pitch", 99.0))) <= 0.36 and absf(float(boost_data.get("pose_roll", 99.0))) <= bank_limit + 0.12
		var flight_hud := str(hero.call("get_hud_status"))
		flight_clip_hud_verified = flight_hud.contains("FLIGHT") and flight_hud.contains("SPD") and flight_hud.contains("BOOST")
		print("FLIGHT_CLIP_KEYFRAME=02B|SPEED_SCALED_LIFT_SUPPORT")
		print("CLIP_A_FLIGHT_LIFT_FORCE_CHECK=%s|ACTUAL=%.2f|EXPECTED=%.2f" % ["PASS" if flight_clip_lift_verified else "FAIL", observed_lift, expected_lift])
		print("CLIP_A_FLIGHT_TELEMETRY_CHECK=%s|SPEED=%.2f" % ["PASS" if flight_clip_boost_verified else "FAIL", flight_clip_boost_speed])
		print("CLIP_A_BOOST_FOV_RESPONSE_CHECK=%s|FOV=%.2f" % ["PASS" if flight_clip_camera_verified else "FAIL", flight_clip_boost_fov])
		print("CLIP_A_FLIGHT_POSE_CHECK=%s" % ["PASS" if flight_clip_pose_verified else "FAIL"])
		print("CLIP_A_FLIGHT_HUD_CHECK=%s" % ["PASS" if flight_clip_hud_verified else "FAIL"])
		Input.action_release("boost")
		flight_clip_keyframe = 3
		print("FLIGHT_CLIP_KEYFRAME=03|BOOST_RELEASE_MOMENTUM_AND_FOV_RECOVERY")
	if flight_clip_elapsed >= 1.52 and flight_clip_keyframe < 4:
		var release_data := _read_flight_telemetry()
		flight_clip_boost_speed = maxf(flight_clip_boost_speed, 0.01)
		flight_clip_momentum_verified = not bool(release_data.get("boosting", true)) and float(release_data.get("speed", 0.0)) >= maxf(5.0, flight_clip_boost_speed * 0.55)
		flight_clip_camera_recovery_verified = float(release_data.get("camera_fov", 999.0)) < flight_clip_boost_fov
		flight_clip_dive_start_vertical_speed = float(release_data.get("vertical_speed", 0.0))
		flight_clip_dive_start_speed = float(release_data.get("speed", 0.0))
		print("CLIP_A_BOOST_RELEASE_DECAY_CHECK=%s|SPEED=%.2f" % ["PASS" if flight_clip_momentum_verified else "FAIL", float(release_data.get("speed", 0.0))])
		print("CLIP_A_BOOST_FOV_RECOVERY_CHECK=%s" % ["PASS" if flight_clip_camera_recovery_verified else "FAIL"])
		Input.action_release("move_forward")
		Input.action_press("descend")
		flight_clip_keyframe = 4
		print("FLIGHT_CLIP_KEYFRAME=04|DIVE_THRUST_ENTRY")
	if flight_clip_elapsed >= 1.76 and flight_clip_keyframe < 5:
		var dive_data := _read_flight_telemetry()
		var dive_vertical_speed := float(dive_data.get("vertical_speed", 0.0))
		var dive_horizontal_speed := float(dive_data.get("speed", 0.0))
		flight_clip_dive_thrust_verified = bool(dive_data.get("flying", false)) and dive_vertical_speed < flight_clip_dive_start_vertical_speed - 0.8 and dive_vertical_speed < -0.8
		flight_clip_dive_speed_verified = dive_horizontal_speed >= maxf(4.0, flight_clip_dive_start_speed * 0.65)
		var dive_hud := str(hero.call("get_hud_status"))
		flight_clip_dive_hud_verified = dive_hud.contains("DIVE") and dive_hud.contains("SPD")
		var dive_visual_root := hero.get_node_or_null("HeroVisualRoot") as Node3D
		var dive_bank_limit := float(hero.get("maximum_bank_angle"))
		flight_clip_dive_pose_verified = dive_visual_root != null and dive_visual_root.is_visible_in_tree() and absf(dive_visual_root.rotation.x) <= 0.65 and absf(dive_visual_root.rotation.z) <= dive_bank_limit + 0.12
		var dive_camera := get_viewport().get_camera_3d()
		if dive_camera != null:
			var dive_target := hero.global_position + Vector3.UP
			var dive_screen_position := dive_camera.unproject_position(dive_target)
			var dive_viewport := get_viewport().get_visible_rect()
			var dive_safe_frame := Rect2(dive_viewport.position + dive_viewport.size * 0.08, dive_viewport.size * 0.84)
			flight_clip_dive_camera_verified = dive_camera.fov >= 65.0 and dive_camera.fov <= 95.0 and not dive_camera.is_position_behind(dive_target) and dive_safe_frame.has_point(dive_screen_position)
		print("CLIP_A_DIVE_THRUST_RESPONSE_CHECK=%s|VERTICAL_SPEED=%.2f" % ["PASS" if flight_clip_dive_thrust_verified else "FAIL", dive_vertical_speed])
		print("CLIP_A_DIVE_MOMENTUM_RETENTION_CHECK=%s|SPEED=%.2f" % ["PASS" if flight_clip_dive_speed_verified else "FAIL", dive_horizontal_speed])
		print("CLIP_A_DIVE_POSE_CHECK=%s" % ["PASS" if flight_clip_dive_pose_verified else "FAIL"])
		print("CLIP_A_DIVE_CAMERA_FRAME_CHECK=%s" % ["PASS" if flight_clip_dive_camera_verified else "FAIL"])
		print("CLIP_A_DIVE_HUD_CHECK=%s" % ["PASS" if flight_clip_dive_hud_verified else "FAIL"])
		flight_clip_dive_vertical_speed = dive_vertical_speed
		Input.action_release("descend")
		flight_clip_keyframe = 6
		print("FLIGHT_CLIP_KEYFRAME=06|DIVE_INPUT_RELEASE_AND_RECOVERY")
	if flight_clip_elapsed >= 2.35 and flight_clip_keyframe < 7:
		var recovery_data := _read_flight_telemetry()
		var recovery_vertical_speed := float(recovery_data.get("vertical_speed", -999.0))
		var recovery_hud := str(hero.call("get_hud_status"))
		flight_clip_dive_recovery_verified = bool(recovery_data.get("flying", false)) \
			and recovery_vertical_speed > flight_clip_dive_vertical_speed + 4.0 \
			and recovery_vertical_speed >= -0.8 \
			and recovery_hud.contains("FLIGHT") and not recovery_hud.contains("DIVE")
		print("CLIP_A_DIVE_RECOVERY_CHECK=%s|VERTICAL_SPEED=%.2f" % ["PASS" if flight_clip_dive_recovery_verified else "FAIL", recovery_vertical_speed])
		flight_clip_keyframe = 7
		print("FLIGHT_CLIP_KEYFRAME=07|RETURN_TO_LEVEL_FLIGHT")
	if flight_clip_elapsed >= 2.45:
		_finish_flight_clip(flight_clip_entry_verified and flight_clip_boost_verified and flight_clip_camera_verified and flight_clip_pose_verified and flight_clip_hud_verified and flight_clip_momentum_verified and flight_clip_camera_recovery_verified and flight_clip_dive_thrust_verified and flight_clip_dive_speed_verified and flight_clip_dive_pose_verified and flight_clip_dive_camera_verified and flight_clip_dive_hud_verified and flight_clip_dive_recovery_verified and flight_clip_lift_verified)

func _finish_flight_clip(passed: bool) -> void:
	Input.action_release("flight_toggle")
	Input.action_release("move_forward")
	Input.action_release("boost")
	Input.action_release("descend")
	print("FLIGHT_CLIP_ASSERTIONS=%s|COUNT=14" % ["PASS" if passed else "FAIL"])
	print("FLIGHT_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	if not passed:
		push_error("Flight clip failed take-off, boost, camera, pose, HUD or release-momentum verification.")
	get_tree().quit(0 if passed else 1)

func _begin_controller_clip() -> void:
	await get_tree().process_frame
	controller_clip_feedback = ControllerFeedback.new()
	add_child(controller_clip_feedback)
	var controller_canvas := CanvasLayer.new()
	controller_canvas.name = "ControllerQAOverlay"
	add_child(controller_canvas)
	controller_clip_label = Label.new()
	controller_clip_label.position = Vector2(28.0, 34.0)
	controller_clip_label.add_theme_font_size_override("font_size", 26)
	controller_clip_label.add_theme_color_override("font_color", Color(0.36, 0.92, 1.0))
	controller_clip_label.text = "DUALSENSE QA | CONNECTION & HAPTIC SAFETY"
	controller_canvas.add_child(controller_clip_label)
	controller_disconnect_match_verified = ControllerFeedback.should_stop_haptics_for_disconnect(4, 4)
	controller_other_pad_preserved_verified = not ControllerFeedback.should_stop_haptics_for_disconnect(3, 4)
	controller_invalid_pad_ignored_verified = not ControllerFeedback.should_stop_haptics_for_disconnect(-1, -1)
	controller_clip_feedback.call("stop")
	controller_stop_clears_state_verified = float(controller_clip_feedback.get("_pulse_remaining")) == 0.0 and not bool(controller_clip_feedback.get("_pulse_active"))
	controller_clip_keyframe = 1
	print("CONTROLLER_CLIP_KEYFRAME=01|CONNECTED_PAD_STATUS")
	print("CONTROLLER_DISCONNECT_MATCH_CHECK=%s" % ["PASS" if controller_disconnect_match_verified else "FAIL"])
	print("CONTROLLER_OTHER_PAD_PRESERVE_CHECK=%s" % ["PASS" if controller_other_pad_preserved_verified else "FAIL"])
	print("CONTROLLER_INVALID_PAD_GUARD_CHECK=%s" % ["PASS" if controller_invalid_pad_ignored_verified else "FAIL"])
	print("CONTROLLER_STOP_CLEARS_STATE_CHECK=%s" % ["PASS" if controller_stop_clears_state_verified else "FAIL"])

func _process_controller_clip(delta: float) -> void:
	controller_clip_elapsed += delta
	if controller_clip_elapsed >= 0.45 and controller_clip_keyframe < 2:
		controller_clip_keyframe = 2
		var connected := bool(controller_clip_feedback.call("has_controller"))
		controller_clip_label.text = "DUALSENSE QA | " + ("CONTROLLER CONNECTED" if connected else "NO CONTROLLER • SAFE FALLBACK") + "\nDISCONNECT TARGETING • HAPTIC STOP • STATE RESET"
		print("CONTROLLER_CLIP_KEYFRAME=02|DISCONNECT_TARGETED_HAPTIC_STOP")
	if controller_clip_elapsed >= 0.95 and controller_clip_keyframe < 3:
		controller_clip_keyframe = 3
		controller_clip_label.text = "DUALSENSE QA | DISCONNECT CLEANUP VERIFIED\nOTHER CONTROLLERS REMAIN UNAFFECTED"
		print("CONTROLLER_CLIP_KEYFRAME=03|SECONDARY_PAD_PRESERVATION")
	if controller_clip_elapsed >= 1.4:
		_finish_controller_clip(controller_disconnect_match_verified and controller_other_pad_preserved_verified and controller_invalid_pad_ignored_verified and controller_stop_clears_state_verified)

func _finish_controller_clip(passed: bool) -> void:
	if controller_clip_feedback != null:
		controller_clip_feedback.call("stop")
	print("CONTROLLER_CLIP_ASSERTIONS=%s|COUNT=4" % ["PASS" if passed else "FAIL"])
	print("CONTROLLER_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	get_tree().quit(0 if passed else 1)

func _begin_save_clip() -> void:
	await get_tree().process_frame
	var canvas := CanvasLayer.new()
	canvas.name = "SaveQAOverlay"
	add_child(canvas)
	save_clip_label = Label.new()
	save_clip_label.position = Vector2(28.0, 34.0)
	save_clip_label.add_theme_font_size_override("font_size", 26)
	save_clip_label.add_theme_color_override("font_color", Color(0.36, 0.92, 1.0))
	save_clip_label.text = "SAVE QA | VERSIONED SLOT ROUND-TRIP"
	canvas.add_child(save_clip_label)

	save_clip_path = "user://qa_save_clip_%d.json" % OS.get_process_id()
	for candidate_path in [save_clip_path, save_clip_path + ".bak", save_clip_path + ".tmp"]:
		if FileAccess.file_exists(candidate_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate_path))

	var first_payload := {"version": 1, "slot": "qa_clip", "payload": {"sequence": 1}}
	var first_write := SaveManager.save_profile(save_clip_path, first_payload)
	var first_read := SaveManager.load_profile(save_clip_path, 1, "qa_clip")
	var first_data_value: Variant = first_read.get("data", {})
	var first_data: Dictionary = first_data_value if typeof(first_data_value) == TYPE_DICTIONARY else {}
	var first_slot_value: Variant = first_data.get("payload", {})
	var first_slot: Dictionary = first_slot_value if typeof(first_slot_value) == TYPE_DICTIONARY else {}
	var first_round_trip := bool(first_write.get("success", false)) and not bool(first_read.get("used_backup", true)) and int(first_slot.get("sequence", 0)) == 1

	var second_payload := {"version": 1, "slot": "qa_clip", "payload": {"sequence": 2}}
	var second_write := SaveManager.save_profile(save_clip_path, second_payload)
	var second_read := SaveManager.load_profile(save_clip_path, 1, "qa_clip")
	var second_data_value: Variant = second_read.get("data", {})
	var second_data: Dictionary = second_data_value if typeof(second_data_value) == TYPE_DICTIONARY else {}
	var second_slot_value: Variant = second_data.get("payload", {})
	var second_slot: Dictionary = second_slot_value if typeof(second_slot_value) == TYPE_DICTIONARY else {}
	save_clip_round_trip_verified = first_round_trip and bool(second_write.get("success", false)) and not bool(second_read.get("used_backup", true)) and int(second_slot.get("sequence", 0)) == 2
	save_clip_backup_rotation_verified = bool(second_write.get("success", false)) and bool(second_write.get("backup_updated", false))

	var corrupt_file := FileAccess.open(save_clip_path, FileAccess.WRITE)
	var corruption_written := false
	if corrupt_file != null:
		corrupt_file.store_string("{corrupt")
		corrupt_file.flush()
		corruption_written = corrupt_file.get_error() == OK
		corrupt_file.close()
	var recovered := SaveManager.load_profile(save_clip_path, 1, "qa_clip") if corruption_written else {}
	var recovered_data_value: Variant = recovered.get("data", {})
	var recovered_data: Dictionary = recovered_data_value if typeof(recovered_data_value) == TYPE_DICTIONARY else {}
	var recovered_slot_value: Variant = recovered_data.get("payload", {})
	var recovered_slot: Dictionary = recovered_slot_value if typeof(recovered_slot_value) == TYPE_DICTIONARY else {}
	save_clip_backup_recovery_verified = corruption_written and bool(recovered.get("used_backup", false)) and int(recovered_slot.get("sequence", 0)) == 1
	save_clip_temp_cleanup_verified = not FileAccess.file_exists(save_clip_path + ".tmp")
	save_clip_keyframe = 1
	print("SAVE_CLIP_KEYFRAME=01|SAVE_SLOT_ROUND_TRIP")
	print("SAVE_CLIP_ROUND_TRIP_CHECK=%s" % ["PASS" if save_clip_round_trip_verified else "FAIL"])

func _process_save_clip(delta: float) -> void:
	save_clip_elapsed += delta
	if save_clip_elapsed >= 0.45 and save_clip_keyframe < 2:
		save_clip_keyframe = 2
		save_clip_label.text = "SAVE QA | PREVIOUS PROFILE ROTATED TO RECOVERY BACKUP"
		print("SAVE_CLIP_KEYFRAME=02|BACKUP_ROTATION")
		print("SAVE_CLIP_BACKUP_ROTATION_CHECK=%s" % ["PASS" if save_clip_backup_rotation_verified else "FAIL"])
	if save_clip_elapsed >= 0.95 and save_clip_keyframe < 3:
		save_clip_keyframe = 3
		save_clip_label.text = "SAVE QA | CORRUPT PRIMARY • RESTORE FROM BACKUP"
		print("SAVE_CLIP_KEYFRAME=03|CORRUPT_PRIMARY_BACKUP_RECOVERY")
		print("SAVE_CLIP_BACKUP_RECOVERY_CHECK=%s" % ["PASS" if save_clip_backup_recovery_verified else "FAIL"])
		print("SAVE_CLIP_TEMP_FILE_CLEANUP_CHECK=%s" % ["PASS" if save_clip_temp_cleanup_verified else "FAIL"])
	if save_clip_elapsed >= 1.4:
		_finish_save_clip(save_clip_round_trip_verified and save_clip_backup_rotation_verified and save_clip_backup_recovery_verified and save_clip_temp_cleanup_verified)

func _finish_save_clip(passed: bool) -> void:
	var cleanup_ok := true
	for candidate_path in [save_clip_path, save_clip_path + ".bak", save_clip_path + ".tmp"]:
		if FileAccess.file_exists(candidate_path):
			var remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate_path))
			if remove_error != OK:
				cleanup_ok = false
	passed = passed and cleanup_ok
	print("SAVE_CLIP_TEMP_PROFILE_CLEANUP_CHECK=%s" % ["PASS" if cleanup_ok else "FAIL"])
	print("SAVE_CLIP_ASSERTIONS=%s|COUNT=4" % ["PASS" if passed else "FAIL"])
	print("SAVE_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	if not passed:
		push_error("Save clip failed round-trip, backup rotation, recovery or temporary-file cleanup verification.")
	get_tree().quit(0 if passed else 1)

func _begin_ui_clip() -> void:
	await get_tree().process_frame
	ui_hud = get_tree().get_first_node_in_group("game_hud")
	if ui_hud == null or not ui_hud.has_method("_set_progression_panel_visible") or not ui_hud.has_method("_set_progression_category"):
		push_error("UI clip requires the live hero progression panel and category API.")
		_finish_ui_clip(false)
		return
	ui_hud.call("_set_progression_panel_visible", true)
	ui_hud.call("_set_progression_category", "FLIGHT")
	all_category_views_valid = _progression_view_is_single(ui_hud, "FLIGHT")
	await get_tree().process_frame
	var panel := ui_hud.get("progression_panel") as PanelContainer
	if panel == null or not panel.visible:
		push_error("UI clip could not open the hero progression panel.")
		_finish_ui_clip(false)
		return
	var skill_points_before_clip := int(ui_hud.get("progression_skill_points"))
	ui_hud.set("progression_skill_points", 0)
	ui_hud.call("_refresh_progression_panel")
	var zero_point_list := ui_hud.get("progression_list") as VBoxContainer
	var zero_point_button := zero_point_list.get_node_or_null("Skill_flight_speed") as Button if zero_point_list != null else null
	zero_point_guidance_verified = zero_point_button != null and zero_point_button.disabled and zero_point_button.tooltip_text.contains("Complete missions to earn points")
	ui_hud.set("progression_skill_points", skill_points_before_clip)
	ui_hud.call("_refresh_progression_panel")
	print("UI_CLIP_SKILL_POINT_LOCKOUT_CHECK=%s" % ["PASS" if zero_point_guidance_verified else "FAIL"])
	ui_clip_ready = true
	elapsed = 0.0
	ui_clip_keyframe = 1
	print("UI_CLIP_CHOREOGRAPHY_STARTED")
	print("UI_CLIP_KEYFRAME=01|FLIGHT_TREE")

func _process_ui_clip(delta: float) -> void:
	elapsed += delta
	if elapsed >= 1.0 and ui_clip_keyframe < 2:
		ui_clip_keyframe = 2
		ui_hud.call("_set_progression_category", "COMBAT")
		all_category_views_valid = all_category_views_valid and _progression_view_is_single(ui_hud, "COMBAT")
		print("UI_CLIP_KEYFRAME=02|COMBAT_TREE")
	if elapsed >= 2.0 and ui_clip_keyframe < 3:
		ui_clip_keyframe = 3
		ui_hud.call("_set_progression_category", "RESILIENCE")
		all_category_views_valid = all_category_views_valid and _progression_view_is_single(ui_hud, "RESILIENCE")
		print("UI_CLIP_KEYFRAME=03|RESILIENCE_TREE")
	if elapsed >= 3.0 and ui_clip_keyframe < 4:
		ui_clip_keyframe = 4
		ui_hud.call("_set_progression_category", "SUIT_MODS")
		all_category_views_valid = all_category_views_valid and _progression_view_is_single(ui_hud, "SUIT_MODS")
		print("UI_CLIP_KEYFRAME=04|SUIT_MODS")
	if elapsed >= 3.5 and ui_clip_keyframe < 5:
		ui_clip_keyframe = 5
		var effects_label := ui_hud.get("progression_effects_label") as Label
		var mods_list := ui_hud.get("progression_list") as VBoxContainer
		var aerial_effect := mods_list.get_node_or_null("SuitModEffect_aerial_capacitor") as Label if mods_list != null else null
		live_output_verified = effects_label != null and effects_label.text.contains("LIVE OUTPUT |") and effects_label.text.contains("FLIGHT SPEED") and aerial_effect != null and aerial_effect.text.contains("VS ACTIVE:")
		print("UI_CLIP_KEYFRAME=05|LIVE_OUTPUT_AND_MOD_COMPARISON")
		print("UI_CLIP_LIVE_OUTPUT_CHECK=%s" % ["PASS" if live_output_verified else "FAIL"])
	if elapsed >= 4.5 and ui_clip_keyframe < 6:
		ui_clip_keyframe = 6
		ui_hud.call("_set_progression_panel_visible", false)
		ui_hud.call("_set_skin_panel_visible", true)
		ui_hud.call("_refresh_skin_panel")
		ui_hud.call("_preview_skin", "genesis_ascendant")
		skin_vault_capture_valid = _skin_vault_view_is_ready(ui_hud, "genesis_ascendant")
		skin_unlock_progress_verified = _verify_skin_unlock_progress(ui_hud)
		print("UI_CLIP_KEYFRAME=06|ARMOUR_VAULT_AND_UNLOCK_PROGRESS")
		print("UI_CLIP_UNLOCK_PROGRESS_CHECK=%s" % ["PASS" if skin_unlock_progress_verified else "FAIL"])
	if elapsed >= 5.2 and ui_clip_keyframe < 7:
		ui_clip_keyframe = 7
		var zoom_label := ui_hud.get("skin_preview_zoom_label") as Label
		var preview_model := ui_hud.get("skin_preview_model") as Node3D
		ui_hud.call("_set_skin_preview_zoom", 1.15)
		skin_zoom_verified = zoom_label != null and zoom_label.text == "ZOOM 115%" and preview_model != null and is_equal_approx(preview_model.scale.x, 1.15)
		print("UI_CLIP_KEYFRAME=07|ARMOUR_VAULT_ZOOM_CONTROLS")
		print("UI_CLIP_ZOOM_CHECK=%s" % ["PASS" if skin_zoom_verified else "FAIL"])
		ui_hud.call("_reset_skin_preview_view")
	if elapsed >= 5.8 and ui_clip_keyframe < 8:
		ui_clip_keyframe = 8
		skin_pinch_verified = _verify_skin_preview_pinch(ui_hud)
		print("UI_CLIP_KEYFRAME=08|ARMOUR_VAULT_PINCH_ZOOM")
		print("UI_CLIP_PINCH_CHECK=%s" % ["PASS" if skin_pinch_verified else "FAIL"])
	if elapsed >= 6.3 and ui_clip_keyframe < 9:
		ui_clip_keyframe = 9
		skin_orbit_pause_verified = _verify_skin_preview_orbit_pause(ui_hud)
		print("UI_CLIP_KEYFRAME=09|ARMOUR_VAULT_MANUAL_INSPECTION")
		print("UI_CLIP_ORBIT_PAUSE_CHECK=%s" % ["PASS" if skin_orbit_pause_verified else "FAIL"])
	if elapsed >= 6.7 and ui_clip_keyframe < 10:
		ui_clip_keyframe = 10
		skin_catalog_filters_verified = _verify_skin_catalog_filters(ui_hud)
		print("UI_CLIP_KEYFRAME=10|ARMOUR_VAULT_CATALOG_FILTERS")
		print("UI_CLIP_SKIN_FILTER_CHECK=%s" % ["PASS" if skin_catalog_filters_verified else "FAIL"])
	if elapsed >= 6.85 and ui_clip_keyframe < 11:
		ui_clip_keyframe = 11
		skin_catalog_search_verified = _verify_skin_catalog_search(ui_hud)
		print("UI_CLIP_KEYFRAME=11|ARMOUR_VAULT_LIVE_SEARCH")
		print("UI_CLIP_SKIN_SEARCH_CHECK=%s" % ["PASS" if skin_catalog_search_verified else "FAIL"])
	if elapsed >= 7.0 and ui_clip_keyframe < 12:
		ui_clip_keyframe = 12
		var points_before_reward := int(ui_hud.get("progression_skill_points"))
		var notice_before_reward := str(ui_hud.get("capture_notice"))
		var notice_time_before_reward := float(ui_hud.get("capture_notice_time"))
		var awarded_points: int = int(ui_hud.call("_award_progression_skill_points", 2, "QA CLIP", false))
		var reward_feedback_valid := awarded_points == 2 and int(ui_hud.get("progression_skill_points")) == points_before_reward + 2 and str(ui_hud.get("capture_notice")) == "+2 SKILL POINTS • QA CLIP"
		ui_hud.set("progression_skill_points", 999)
		var maxed_award: int = int(ui_hud.call("_award_progression_skill_points", 1, "QA CLIP", false))
		var maxed_feedback_valid := maxed_award == 0 and str(ui_hud.get("capture_notice")) == "SKILL POINTS MAXED • QA CLIP"
		skill_point_reward_verified = reward_feedback_valid and maxed_feedback_valid
		ui_hud.set("progression_skill_points", points_before_reward)
		ui_hud.set("capture_notice", notice_before_reward)
		ui_hud.set("capture_notice_time", notice_time_before_reward)
		ui_hud.call("_refresh_progression_panel")
		print("UI_CLIP_KEYFRAME=12|SKILL_POINT_REWARD_FEEDBACK")
		print("UI_CLIP_SKILL_POINT_REWARD_CHECK=%s" % ["PASS" if skill_point_reward_verified else "FAIL"])
	if elapsed >= 7.15 and ui_clip_keyframe < 13:
		ui_clip_keyframe = 13
		skin_studio_stage_verified = _verify_skin_preview_studio_stage(ui_hud)
		print("UI_CLIP_KEYFRAME=13|ARMOUR_VAULT_STUDIO_DISPLAY")
		print("UI_CLIP_STUDIO_STAGE_CHECK=%s" % ["PASS" if skin_studio_stage_verified else "FAIL"])
	if elapsed >= 7.22 and ui_clip_keyframe < 14:
		ui_clip_keyframe = 14
		skill_tree_prerequisites_verified = _verify_skill_tree_prerequisites(ui_hud)
		print("UI_CLIP_KEYFRAME=14|SKILL_TREE_PREREQUISITE_LOCKS")
		print("UI_CLIP_SKILL_TREE_PATH_CHECK=%s" % ["PASS" if skill_tree_prerequisites_verified else "FAIL"])
		print("UI_CLIP_SKILL_TREE_CHAIN_CHECK=%s" % ["PASS" if skill_tree_prerequisites_verified else "FAIL"])
	if elapsed >= 7.26 and ui_clip_keyframe < 15:
		ui_clip_keyframe = 15
		var responsive_layout_verified := _verify_skin_preview_responsive_layout(ui_hud)
		print("UI_CLIP_KEYFRAME=15|ARMOUR_VAULT_RESPONSIVE_VIEWPORT")
		print("UI_CLIP_RESPONSIVE_LAYOUT_CHECK=%s" % ["PASS" if responsive_layout_verified else "FAIL"])
	if elapsed >= 7.28 and ui_clip_keyframe < 16:
		ui_clip_keyframe = 16
		var development_layout_verified := _verify_progression_panel_responsive_layout(ui_hud)
		print("UI_CLIP_KEYFRAME=16|HERO_DEVELOPMENT_RESPONSIVE_PANEL")
		print("UI_CLIP_DEVELOPMENT_LAYOUT_CHECK=%s" % ["PASS" if development_layout_verified else "FAIL"])
	if elapsed >= 7.29 and ui_clip_keyframe < 17:
		ui_clip_keyframe = 17
		progression_input_targets_verified = _verify_progression_input_targets(ui_hud)
		print("UI_CLIP_KEYFRAME=17|PROGRESSION_TOUCH_TARGETS_AND_FOCUS_NAVIGATION")
		print("UI_CLIP_INPUT_TARGET_CHECK=%s" % ["PASS" if progression_input_targets_verified else "FAIL"])
	if elapsed >= 7.31 and ui_clip_keyframe < 18:
		ui_clip_keyframe = 18
		progression_vertical_focus_verified = _verify_progression_vertical_focus(ui_hud)
		print("UI_CLIP_KEYFRAME=18|PROGRESSION_VERTICAL_FOCUS_BRIDGE")
		print("UI_CLIP_VERTICAL_FOCUS_CHECK=%s" % ["PASS" if progression_vertical_focus_verified else "FAIL"])
	if elapsed >= 7.33 and ui_clip_keyframe < 19:
		ui_clip_keyframe = 19
		progression_overlay_focus_verified = _verify_progression_overlay_focus_return(ui_hud)
		print("UI_CLIP_KEYFRAME=19|PROGRESSION_OVERLAY_FOCUS_RETURN")
		print("UI_CLIP_OVERLAY_FOCUS_CHECK=%s" % ["PASS" if progression_overlay_focus_verified else "FAIL"])
	if elapsed >= 7.38:
		var panel := ui_hud.get("progression_panel") as PanelContainer if ui_hud != null else null
		var category_valid: bool = ui_hud != null and str(ui_hud.get("progression_category")) == "SUIT_MODS" and all_category_views_valid and _progression_view_is_single(ui_hud, "SUIT_MODS")
		var mods_list := ui_hud.get("progression_list") as VBoxContainer if ui_hud != null else null
		var mods_valid := mods_list != null and mods_list.find_child("SuitModsSection", false, false) != null
		_finish_ui_clip(not (panel != null and panel.visible) and category_valid and mods_valid and progression_vertical_focus_verified and progression_overlay_focus_verified and live_output_verified and skin_vault_capture_valid and skin_unlock_progress_verified and skin_catalog_filters_verified and skin_catalog_search_verified and skin_zoom_verified and skin_pinch_verified and skin_orbit_pause_verified and zero_point_guidance_verified and skill_point_reward_verified and skin_studio_stage_verified and skill_tree_prerequisites_verified and _verify_skin_preview_responsive_layout(ui_hud) and _verify_progression_panel_responsive_layout(ui_hud) and progression_input_targets_verified and _skin_vault_view_is_ready(ui_hud, "genesis_ascendant"))

var progression_vertical_focus_verified: bool = false
var progression_overlay_focus_verified: bool = false

func _verify_progression_vertical_focus(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_wire_progression_vertical_focus") or not hud.has_method("_set_progression_category"):
		return false
	var tabs := hud.get("progression_tabs") as HBoxContainer
	var list := hud.get("progression_list") as VBoxContainer
	if tabs == null or list == null:
		return false
	var saved_category := str(hud.get("progression_category"))
	var valid := true
	var verified_action_count := 0
	for category in ["FLIGHT", "COMBAT", "RESILIENCE", "SUIT_MODS"]:
		hud.call("_set_progression_category", category)
		hud.call("_wire_progression_vertical_focus")
		var tab := tabs.get_node_or_null(NodePath("ProgressionTab_" + category)) as Button
		var actions: Array[Button] = []
		for child in list.get_children():
			var action := child as Button
			if action != null and not action.disabled:
				actions.append(action)
		if tab == null or actions.is_empty():
			valid = false
			continue
		verified_action_count += actions.size()
		valid = valid and tab.get_node_or_null(tab.focus_neighbor_bottom) == actions[0] and tab.get_node_or_null(tab.focus_neighbor_top) == actions[actions.size() - 1] and actions[0].get_node_or_null(actions[0].focus_neighbor_top) == tab and actions[actions.size() - 1].get_node_or_null(actions[actions.size() - 1].focus_neighbor_bottom) == tab
		for action_index in range(actions.size()):
			var action := actions[action_index]
			if action_index > 0:
				valid = valid and action.get_node_or_null(action.focus_neighbor_top) == actions[action_index - 1]
			if action_index < actions.size() - 1:
				valid = valid and action.get_node_or_null(action.focus_neighbor_bottom) == actions[action_index + 1]
	hud.call("_set_progression_category", saved_category)
	return valid and verified_action_count > 0

func _verify_progression_overlay_focus_return(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_set_progression_panel_visible") or not hud.has_method("_set_skin_panel_visible"):
		return false
	var panel := hud.get("progression_panel") as PanelContainer
	var skin_panel := hud.get("skin_panel") as PanelContainer
	var entry := hud.get("progression_open_button") as Button
	var tabs := hud.get("progression_tabs") as HBoxContainer
	var viewport := hud.get_viewport()
	if panel == null or skin_panel == null or entry == null or tabs == null or viewport == null:
		return false
	var previous_panel_visible := panel.visible
	var previous_skin_visible := skin_panel.visible
	hud.call("_set_progression_panel_visible", true)
	var active_tab := tabs.get_node_or_null(NodePath("ProgressionTab_" + str(hud.get("progression_category")))) as Button
	var focus_entered_panel := active_tab != null and viewport.gui_get_focus_owner() == active_tab
	hud.call("_set_progression_panel_visible", false)
	var focus_returned_to_entry := viewport.gui_get_focus_owner() == entry
	hud.call("_set_progression_panel_visible", previous_panel_visible)
	hud.call("_set_skin_panel_visible", previous_skin_visible)
	return focus_entered_panel and focus_returned_to_entry

func _verify_progression_input_targets(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_set_progression_panel_visible") or not hud.has_method("_set_progression_category"):
		return false
	var panel := hud.get("progression_panel") as PanelContainer
	var tabs := hud.get("progression_tabs") as HBoxContainer
	var upgrade_list := hud.get("progression_list") as VBoxContainer
	if panel == null or tabs == null or upgrade_list == null or tabs.get_child_count() != 4:
		return false
	var prior_panel_visible := panel.visible
	var prior_skin_visible := bool((hud.get("skin_panel") as PanelContainer).visible) if hud.get("skin_panel") is PanelContainer else false
	var prior_category := str(hud.get("progression_category"))
	hud.call("_set_progression_panel_visible", true)
	var valid := true
	var tab_total := tabs.get_child_count()
	for tab_index in range(tab_total):
		var tab := tabs.get_child(tab_index) as Button
		var expected_left := tabs.get_child((tab_index - 1 + tab_total) % tab_total) as Button
		var expected_right := tabs.get_child((tab_index + 1) % tab_total) as Button
		var actual_left := tab.get_node_or_null(tab.focus_neighbor_left) as Button if tab != null else null
		var actual_right := tab.get_node_or_null(tab.focus_neighbor_right) as Button if tab != null else null
		valid = valid and tab != null and tab.custom_minimum_size.y >= 44.0 and tab.focus_mode == Control.FOCUS_ALL and actual_left == expected_left and actual_right == expected_right
	var target_count := 0
	for category in ["FLIGHT", "COMBAT", "RESILIENCE", "SUIT_MODS"]:
		hud.call("_set_progression_category", category)
		for child in upgrade_list.get_children():
			var button := child as Button
			if button == null:
				continue
			var button_name := str(button.name)
			if button_name.begins_with("Skill_") or button_name.begins_with("SuitMod_"):
				target_count += 1
				valid = valid and button.custom_minimum_size.y >= 48.0 and button.focus_mode == Control.FOCUS_ALL
	hud.call("_set_progression_category", prior_category)
	hud.call("_set_progression_panel_visible", prior_panel_visible)
	if hud.has_method("_set_skin_panel_visible"):
		hud.call("_set_skin_panel_visible", prior_skin_visible)
	return valid and target_count > 0

func _verify_progression_panel_responsive_layout(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_get_progression_panel_layout") or not hud.has_method("_set_progression_panel_visible") or not hud.has_method("_is_progression_viewport_bounds_checkable"):
		return false
	var portrait_layout: Dictionary = hud.call("_get_progression_panel_layout", Vector2(360.0, 800.0))
	var desktop_layout: Dictionary = hud.call("_get_progression_panel_layout", Vector2(1280.0, 720.0))
	var portrait_panel_size: Vector2 = portrait_layout["panel_size"]
	var portrait_scroll_size: Vector2 = portrait_layout["scroll_size"]
	var desktop_panel_size: Vector2 = desktop_layout["panel_size"]
	var desktop_scroll_size: Vector2 = desktop_layout["scroll_size"]
	var sample_layouts_valid := portrait_panel_size.x <= 324.0 and portrait_scroll_size.x <= portrait_panel_size.x - 20.0 and is_equal_approx(desktop_panel_size.x, 390.0) and is_equal_approx(desktop_scroll_size.x, 370.0)
	var panel := hud.get("progression_panel") as PanelContainer
	var progression_scroll := panel.find_child("ProgressionScroll", true, false) as ScrollContainer if panel != null else null
	var prior_progression_visible := panel.visible if panel != null else false
	var prior_skin_visible := bool((hud.get("skin_panel") as PanelContainer).visible) if hud.get("skin_panel") is PanelContainer else false
	hud.call("_set_progression_panel_visible", true)
	var viewport := get_viewport()
	var viewport_size := viewport.get_visible_rect().size if viewport != null else Vector2.ZERO
	var expected_live_layout: Dictionary = hud.call("_get_progression_panel_layout", viewport_size)
	var expected_panel_size: Vector2 = expected_live_layout["panel_size"]
	var expected_scroll_size: Vector2 = expected_live_layout["scroll_size"]
	var viewport_bounds_checkable := bool(hud.call("_is_progression_viewport_bounds_checkable", viewport_size))
	var live_bounds_valid := panel != null and (not viewport_bounds_checkable or (panel.size.x <= viewport_size.x - 36.0 + 0.5 and panel.size.y <= viewport_size.y - 88.0 + 0.5))
	var live_layout_valid := panel != null and panel.visible and panel.custom_minimum_size.is_equal_approx(expected_panel_size) and panel.position == Vector2(18.0, 68.0) and live_bounds_valid
	var scroll_layout_valid := progression_scroll != null and progression_scroll.custom_minimum_size.is_equal_approx(expected_scroll_size)
	var nested_scroll_valid := progression_scroll != null and progression_scroll.get_parent() != panel
	hud.call("_set_progression_panel_visible", prior_progression_visible)
	if hud.has_method("_set_skin_panel_visible"):
		hud.call("_set_skin_panel_visible", prior_skin_visible)
	return sample_layouts_valid and live_layout_valid and scroll_layout_valid and nested_scroll_valid


func _verify_skin_preview_responsive_layout(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_get_skin_preview_layout") or not hud.has_method("_refresh_skin_preview_layout"):
		return false
	var portrait_layout: Dictionary = hud.call("_get_skin_preview_layout", Vector2(360.0, 800.0))
	var desktop_layout: Dictionary = hud.call("_get_skin_preview_layout", Vector2(1280.0, 720.0))
	var portrait_panel: Vector2 = portrait_layout["panel_size"]
	var portrait_preview: Vector2i = portrait_layout["preview_size"]
	var desktop_panel: Vector2 = desktop_layout["panel_size"]
	var desktop_preview: Vector2i = desktop_layout["preview_size"]
	var portrait_aspect := float(portrait_preview.x) / maxf(1.0, float(portrait_preview.y))
	var samples_valid := portrait_panel.x <= 324.0 and portrait_preview.x <= portrait_panel.x - 20.0 and absf(portrait_aspect - (350.0 / 220.0)) <= 0.02 and is_equal_approx(desktop_panel.x, 370.0) and desktop_preview == Vector2i(350, 220)
	var preview_viewport := hud.get("skin_preview_viewport") as SubViewport
	var preview_container := preview_viewport.get_parent() as SubViewportContainer if preview_viewport != null else null
	hud.call("_refresh_skin_preview_layout")
	var live_size_valid := preview_viewport != null and preview_container != null and preview_viewport.size == Vector2i(roundi(preview_container.custom_minimum_size.x), roundi(preview_container.custom_minimum_size.y))
	var resize_viewport := get_viewport()
	var resize_connected := resize_viewport != null and resize_viewport.size_changed.is_connected(Callable(hud, "_refresh_skin_preview_layout"))
	return samples_valid and live_size_valid and resize_connected


func _verify_skill_tree_prerequisites(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_is_progression_skill_available"):
		return false
	var saved_unlocked: Array[String] = hud.get("unlocked_skill_ids").duplicate()
	var saved_points := int(hud.get("progression_skill_points"))
	var original_category := str(hud.get("progression_category"))
	var progression_list := hud.get("progression_list") as VBoxContainer
	var branches: Array[Dictionary] = [
		{"category":"FLIGHT", "first":"flight_speed", "second":"flight_control", "third":"vertical_lift"},
		{"category":"COMBAT", "first":"pulse_amplifier", "second":"impact_radius", "third":"rapid_approach"},
		{"category":"RESILIENCE", "first":"air_brakes", "second":"stable_hover", "third":"grounding"}
	]
	var valid := progression_list != null
	hud.set("unlocked_skill_ids", [])
	hud.set("progression_skill_points", 4)
	for branch in branches:
		hud.set("progression_skill_points", 4)
		hud.call("_set_progression_category", str(branch["category"]))
		var first_id := str(branch["first"])
		var second_id := str(branch["second"])
		var third_id := str(branch["third"])
		var branch_category := str(branch["category"])
		var path_row := progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
		var path_progress := progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
		var first_path := path_row.get_node_or_null(NodePath("PathNode_" + first_id)) as Label if path_row != null else null
		var second_path := path_row.get_node_or_null(NodePath("PathNode_" + second_id)) as Label if path_row != null else null
		var third_path := path_row.get_node_or_null(NodePath("PathNode_" + third_id)) as Label if path_row != null else null
		valid = valid and path_row != null and path_row.get_child_count() == 5 and first_path != null and first_path.text == "◉ 1" and second_path != null and second_path.text == "○ 2" and third_path != null and third_path.text == "○ 3" and path_progress != null and is_equal_approx(path_progress.value, 0.0)
		var second_button := progression_list.get_node_or_null(NodePath("Skill_" + second_id)) as Button if progression_list != null else null
		var third_button := progression_list.get_node_or_null(NodePath("Skill_" + third_id)) as Button if progression_list != null else null
		valid = valid and second_button != null and second_button.disabled and second_button.text.begins_with("LOCKED") and third_button != null and third_button.disabled
		hud.call("_unlock_progression_skill", first_id, false)
		path_row = progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
		path_progress = progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
		first_path = path_row.get_node_or_null(NodePath("PathNode_" + first_id)) as Label if path_row != null else null
		second_path = path_row.get_node_or_null(NodePath("PathNode_" + second_id)) as Label if path_row != null else null
		third_path = path_row.get_node_or_null(NodePath("PathNode_" + third_id)) as Label if path_row != null else null
		valid = valid and first_path != null and first_path.text == "● 1" and second_path != null and second_path.text == "◉ 2" and third_path != null and third_path.text == "○ 3" and path_progress != null and is_equal_approx(path_progress.value, 1.0)
		second_button = progression_list.get_node_or_null(NodePath("Skill_" + second_id)) as Button if progression_list != null else null
		third_button = progression_list.get_node_or_null(NodePath("Skill_" + third_id)) as Button if progression_list != null else null
		valid = valid and second_button != null and not second_button.disabled and third_button != null and third_button.disabled
		hud.call("_unlock_progression_skill", second_id, false)
		path_row = progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
		path_progress = progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
		first_path = path_row.get_node_or_null(NodePath("PathNode_" + first_id)) as Label if path_row != null else null
		second_path = path_row.get_node_or_null(NodePath("PathNode_" + second_id)) as Label if path_row != null else null
		third_path = path_row.get_node_or_null(NodePath("PathNode_" + third_id)) as Label if path_row != null else null
		valid = valid and first_path != null and first_path.text == "● 1" and second_path != null and second_path.text == "● 2" and third_path != null and third_path.text == "◉ 3" and path_progress != null and is_equal_approx(path_progress.value, 2.0)
		third_button = progression_list.get_node_or_null(NodePath("Skill_" + third_id)) as Button if progression_list != null else null
		valid = valid and third_button != null and not third_button.disabled
		hud.call("_unlock_progression_skill", third_id, false)
		path_row = progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
		path_progress = progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
		first_path = path_row.get_node_or_null(NodePath("PathNode_" + first_id)) as Label if path_row != null else null
		second_path = path_row.get_node_or_null(NodePath("PathNode_" + second_id)) as Label if path_row != null else null
		third_path = path_row.get_node_or_null(NodePath("PathNode_" + third_id)) as Label if path_row != null else null
		valid = valid and first_path != null and first_path.text == "● 1" and second_path != null and second_path.text == "● 2" and third_path != null and third_path.text == "● 3" and path_progress != null and is_equal_approx(path_progress.value, 3.0)
	hud.set("unlocked_skill_ids", saved_unlocked)
	hud.set("progression_skill_points", saved_points)
	hud.call("_apply_progression_effects")
	hud.call("_set_progression_category", original_category)
	return valid


func _verify_skin_catalog_search(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_set_skin_catalog_search") or not hud.has_method("_set_skin_catalog_filter"):
		return false
	var hero := get_tree().get_first_node_in_group("player")
	var skins := hero.get_node_or_null("SkinUnlockSystem") if hero != null else null
	var search_input := hud.get("skin_catalog_search_input") as LineEdit
	var search_list := hud.get("skin_list") as VBoxContainer
	var count_label := hud.get("skin_catalog_count_label") as Label
	if skins == null or search_input == null or search_list == null or count_label == null or not skins.has_method("get_catalog"):
		return false
	var catalog_value: Variant = skins.call("get_catalog")
	var catalog: Array = catalog_value if catalog_value is Array else []
	var probe: Dictionary = {}
	var filter := "LOCKED"
	for skin_value in catalog:
		if typeof(skin_value) != TYPE_DICTIONARY:
			continue
		var skin_entry: Dictionary = skin_value
		if not bool(skin_entry.get("unlocked", false)):
			probe = skin_entry
			break
	if probe.is_empty() and not catalog.is_empty() and typeof(catalog[0]) == TYPE_DICTIONARY:
		probe = catalog[0]
		filter = "ALL"
	if probe.is_empty():
		return false
	var query := str(probe.get("name", probe.get("id", ""))).strip_edges()
	var previous_filter := str(hud.get("skin_catalog_filter"))
	var previous_search := str(hud.get("skin_catalog_search"))
	var expected_ids: Array[String] = []
	for skin_value in catalog:
		if typeof(skin_value) != TYPE_DICTIONARY:
			continue
		var skin_entry: Dictionary = skin_value
		var status_match := filter == "ALL" or not bool(skin_entry.get("unlocked", false))
		var query_lower := query.to_lower()
		var name_match := str(skin_entry.get("name", "")).to_lower().contains(query_lower) or str(skin_entry.get("id", "")).to_lower().contains(query_lower)
		if status_match and name_match:
			expected_ids.append(str(skin_entry.get("id", "")))
	hud.call("_set_skin_catalog_filter", filter)
	hud.call("_set_skin_catalog_search", query.to_upper())
	search_input.text = query.to_upper()
	var actual_ids: Array[String] = []
	for row_value in search_list.get_children():
		var row := row_value as HBoxContainer
		if row != null and str(row.name).begins_with("SkinRow_"):
			actual_ids.append(str(row.name).trim_prefix("SkinRow_"))
	actual_ids.sort()
	expected_ids.sort()
	var summary_valid := count_label.text.contains(" • SEARCH: " + query.to_upper())
	var results_valid := not expected_ids.is_empty() and actual_ids == expected_ids and summary_valid and search_input.clear_button_enabled
	var id_probe := str(probe.get("id", "")).strip_edges()
	hud.call("_set_skin_catalog_search", "  " + id_probe.to_upper() + "  ")
	var id_rows: Array[String] = []
	for id_row_value in search_list.get_children():
		var id_row := id_row_value as HBoxContainer
		if id_row != null and str(id_row.name).begins_with("SkinRow_"):
			id_rows.append(str(id_row.name).trim_prefix("SkinRow_"))
	var id_search_valid := not id_probe.is_empty() and id_rows.size() == 1 and id_rows[0] == str(probe.get("id", "")) and str(hud.get("skin_catalog_search")) == id_probe.to_upper()
	print("UI_CLIP_SKIN_ID_SEARCH_CHECK=%s" % ["PASS" if id_search_valid else "FAIL"])
	hud.call("_set_skin_catalog_search", "QA_NO_SUCH_SUIT_7E693151")
	search_input.text = "QA_NO_SUCH_SUIT_7E693151"
	var empty_label := search_list.get_node_or_null("SkinCatalogEmptyState") as Label
	var no_match_valid := empty_label != null and empty_label.text == "NO SUITS MATCH: QA_NO_SUCH_SUIT_7E693151"
	print("UI_CLIP_SKIN_SEARCH_EMPTY_QUERY_CHECK=%s" % ["PASS" if no_match_valid else "FAIL"])
	var no_rows := true
	for empty_row_value in search_list.get_children():
		var empty_row := empty_row_value as HBoxContainer
		if empty_row != null and str(empty_row.name).begins_with("SkinRow_"):
			no_rows = false
	hud.call("_set_skin_catalog_search", previous_search)
	search_input.text = previous_search
	hud.call("_set_skin_catalog_filter", previous_filter)
	return results_valid and id_search_valid and no_match_valid and no_rows

func _verify_skin_catalog_filters(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_set_skin_catalog_filter"):
		return false
	var hero := get_tree().get_first_node_in_group("player")
	var skins := hero.get_node_or_null("SkinUnlockSystem") if hero != null else null
	var filter_row := hud.get("skin_catalog_filters") as HBoxContainer
	var count_label := hud.get("skin_catalog_count_label") as Label
	var skin_list := hud.get("skin_list") as VBoxContainer
	if skins == null or filter_row == null or count_label == null or skin_list == null or not skins.has_method("get_catalog"):
		return false
	var catalog_value: Variant = skins.call("get_catalog")
	var catalog: Array = catalog_value if catalog_value is Array else []
	if catalog.is_empty() or filter_row.get_child_count() != 4:
		return false
	var counts: Dictionary = {"ALL":0, "UNLOCKED":0, "LOCKED":0, "EQUIPPED":0}
	for skin_value in catalog:
		if typeof(skin_value) != TYPE_DICTIONARY:
			continue
		counts["ALL"] = int(counts["ALL"]) + 1
		var skin_entry: Dictionary = skin_value
		if bool(skin_entry.get("unlocked", false)):
			counts["UNLOCKED"] = int(counts["UNLOCKED"]) + 1
		else:
			counts["LOCKED"] = int(counts["LOCKED"]) + 1
		if bool(skin_entry.get("equipped", false)):
			counts["EQUIPPED"] = int(counts["EQUIPPED"]) + 1
	var titles: Dictionary = {"ALL":"ALL", "UNLOCKED":"OWNED", "LOCKED":"LOCKED", "EQUIPPED":"EQUIPPED"}
	var original_filter := str(hud.get("skin_catalog_filter"))
	var valid := true
	for filter_id in ["ALL", "UNLOCKED", "LOCKED", "EQUIPPED"]:
		hud.call("_set_skin_catalog_filter", filter_id)
		var expected_rows := int(counts.get(filter_id, 0))
		var actual_rows := 0
		for row_value in skin_list.get_children():
			var row := row_value as HBoxContainer
			if row != null and str(row.name).begins_with("SkinRow_"):
				actual_rows += 1
		var selected_states_valid := true
		for candidate_id in ["ALL", "UNLOCKED", "LOCKED", "EQUIPPED"]:
			var candidate_button := filter_row.get_node_or_null(NodePath("SkinFilter_" + candidate_id)) as Button
			selected_states_valid = selected_states_valid and candidate_button != null and candidate_button.button_pressed == (candidate_id == filter_id)
		var active_button := filter_row.get_node_or_null(NodePath("SkinFilter_" + filter_id)) as Button
		valid = valid and actual_rows == expected_rows and active_button != null and active_button.toggle_mode and active_button.text == "%s %d" % [str(titles[filter_id]), expected_rows] and count_label.text == "SHOWING %d / %d • %s" % [expected_rows, int(counts["ALL"]), str(titles[filter_id])] and selected_states_valid
	hud.call("_set_skin_catalog_filter", original_filter)
	var original_search := str(hud.get("skin_catalog_search"))
	var expected_empty_states: Dictionary = {
		"ALL":"NO SUITS MATCH THIS FILTER",
		"UNLOCKED":"NO OWNED SUITS MATCH THIS FILTER",
		"LOCKED":"NO LOCKED SUITS MATCH THIS FILTER",
		"EQUIPPED":"NO EQUIPPED SUITS MATCH THIS FILTER"
	}
	var empty_feedback_valid := hud.has_method("_get_skin_catalog_empty_state_text")
	if empty_feedback_valid:
		hud.set("skin_catalog_search", "")
		for filter_id in expected_empty_states:
			hud.set("skin_catalog_filter", str(filter_id))
			empty_feedback_valid = empty_feedback_valid and str(hud.call("_get_skin_catalog_empty_state_text")) == str(expected_empty_states[filter_id])
		hud.set("skin_catalog_filter", "LOCKED")
		hud.set("skin_catalog_search", "qa_missing_suit")
		empty_feedback_valid = empty_feedback_valid and str(hud.call("_get_skin_catalog_empty_state_text")) == "NO SUITS MATCH: QA_MISSING_SUIT"
	hud.set("skin_catalog_filter", original_filter)
	hud.set("skin_catalog_search", original_search)
	if hud.has_method("_refresh_skin_panel"):
		hud.call("_refresh_skin_panel")
	print("UI_CLIP_SKIN_FILTER_EMPTY_STATE_CHECK=%s" % ["PASS" if empty_feedback_valid else "FAIL"])
	return valid and empty_feedback_valid

func _verify_skin_preview_studio_stage(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud):
		return false
	var preview_model := hud.get("skin_preview_model") as Node3D
	var preview_viewport := hud.get("skin_preview_viewport") as SubViewport
	if preview_model == null or preview_viewport == null or preview_model.get_parent() == null:
		return false
	var stage := preview_model.get_parent() as Node3D
	if stage == null:
		return false
	var preview_camera := stage.get_node_or_null("SkinPreviewCamera") as Camera3D
	var rim_light := stage.get_node_or_null("PreviewRimLight") as OmniLight3D
	var pedestal := stage.get_node_or_null("PreviewPedestal") as MeshInstance3D
	var accent := stage.get_node_or_null("PreviewPedestalAccent") as MeshInstance3D
	var visible_preview_mesh := false
	for mesh_value in preview_model.find_children("*", "MeshInstance3D", true, false):
		var preview_mesh := mesh_value as MeshInstance3D
		if preview_mesh != null and preview_mesh.mesh != null and preview_mesh.is_visible_in_tree():
			visible_preview_mesh = true
			break
	var preview_frame := Rect2(Vector2.ZERO, Vector2(preview_viewport.size))
	var preview_focus := preview_model.global_position + Vector3.UP
	var preview_camera_framing := preview_camera != null and not preview_camera.is_position_behind(preview_focus) and preview_frame.has_point(preview_camera.unproject_position(preview_focus))
	var valid := preview_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and preview_camera != null and preview_camera.current and is_equal_approx(preview_camera.fov, 38.0) and preview_camera_framing and visible_preview_mesh and rim_light != null and rim_light.light_energy > 1.0 and pedestal != null and pedestal.mesh is CylinderMesh and accent != null and accent.mesh is TorusMesh
	print("UI_CLIP_STUDIO_MODEL_FRAME_CHECK=%s|VISIBLE_MESH=%s" % ["PASS" if preview_camera_framing else "FAIL", "YES" if visible_preview_mesh else "NO"])
	return valid


func _verify_skin_unlock_progress(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_get_skin_unlock_gate_progress"):
		return false
	var hero := get_tree().get_first_node_in_group("player")
	var skins := hero.get_node_or_null("SkinUnlockSystem") if hero != null else null
	var skin_list := hud.get("skin_list") as VBoxContainer
	if skins == null or skin_list == null or not skins.has_method("get_catalog"):
		return false
	var catalog_value: Variant = skins.call("get_catalog")
	var catalog: Array = catalog_value if catalog_value is Array else []
	var bars_valid := not catalog.is_empty()
	for skin_value in catalog:
		if typeof(skin_value) != TYPE_DICTIONARY:
			bars_valid = false
			continue
		var skin_entry: Dictionary = skin_value
		var skin_id := str(skin_entry.get("id", ""))
		var progress_bar := skin_list.get_node_or_null(NodePath("SkinUnlockProgress_" + skin_id)) as ProgressBar
		var expected_progress := float(hud.call("_get_skin_unlock_gate_progress", skin_entry, skins))
		bars_valid = bars_valid and progress_bar != null and is_equal_approx(progress_bar.max_value, 100.0) and is_equal_approx(progress_bar.value, expected_progress)
	var old_missions := int(skins.get("missions_completed"))
	var old_combat := int(skins.get("combat_actions"))
	var old_flight := float(skins.get("flight_distance"))
	var probe: Dictionary = {"id":"clip_gate_probe", "missions":4, "combat":8, "flight":100.0, "unlocked":false}
	skins.set("missions_completed", 2)
	skins.set("combat_actions", 4)
	skins.set("flight_distance", 25.0)
	var uneven_gate := float(hud.call("_get_skin_unlock_gate_progress", probe, skins))
	skins.set("missions_completed", 4)
	skins.set("combat_actions", 8)
	skins.set("flight_distance", 100.0)
	var complete_gate := float(hud.call("_get_skin_unlock_gate_progress", probe, skins))
	skins.set("missions_completed", old_missions)
	skins.set("combat_actions", old_combat)
	skins.set("flight_distance", old_flight)
	var old_missions_text := int(skins.get("missions_completed"))
	var old_combat_text := int(skins.get("combat_actions"))
	var old_flight_text := float(skins.get("flight_distance"))
	skins.set("missions_completed", 2)
	skins.set("combat_actions", 4)
	skins.set("flight_distance", 25.0)
	var requirement_probe: Dictionary = {"id":"clip_remaining_probe", "missions":4, "combat":8, "flight":100.0, "unlocked":false}
	var requirement_text := str(hud.call("_build_skin_unlock_requirement_text", requirement_probe, skins)) if hud.has_method("_build_skin_unlock_requirement_text") else ""
	var remaining_valid := requirement_text.contains("MISSIONS 2/4 (2 LEFT)") and requirement_text.contains("COMBAT 4/8 (4 LEFT)") and requirement_text.contains("FLIGHT 25/100M (75M LEFT)")
	skins.set("missions_completed", old_missions_text)
	skins.set("combat_actions", old_combat_text)
	skins.set("flight_distance", old_flight_text)
	print("UI_CLIP_SKIN_UNLOCK_REMAINING_CHECK=%s" % ["PASS" if remaining_valid else "FAIL"])

	return bars_valid and is_equal_approx(uneven_gate, 25.0) and is_equal_approx(complete_gate, 100.0) and remaining_valid


func _verify_skin_preview_orbit_pause(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_update_skin_preview_orbit") or not hud.has_method("_apply_skin_preview_drag"):
		return false
	var preview_model := hud.get("skin_preview_model") as Node3D
	if preview_model == null or not is_instance_valid(preview_model):
		return false
	hud.call("_set_skin_panel_visible", true)
	hud.set("skin_preview_orbit_pause_timer", 0.0)
	hud.call("_apply_skin_preview_drag", Vector2(8.0, 0.0))
	var hold_armed := float(hud.get("skin_preview_orbit_pause_timer")) > 1.4
	var rotation_before := preview_model.rotation.y
	hud.call("_update_skin_preview_orbit", 0.4)
	var rotation_held := is_equal_approx(preview_model.rotation.y, rotation_before)
	hud.set("skin_preview_orbit_pause_timer", 0.0)
	hud.call("_update_skin_preview_orbit", 0.25)
	var rotation_resumed := not is_equal_approx(preview_model.rotation.y, rotation_before)
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = Vector2(120.0, 140.0)
	touch.pressed = true
	hud.call("_on_skin_preview_gui_input", touch)
	hud.call("_set_skin_panel_visible", false)
	var remaining_touches: Dictionary = hud.get("skin_preview_touch_points")
	var close_cleared := remaining_touches.is_empty() and is_zero_approx(float(hud.get("skin_preview_pinch_distance")))
	hud.call("_set_skin_panel_visible", true)
	hud.call("_reset_skin_preview_view")
	return hold_armed and rotation_held and rotation_resumed and close_cleared

func _verify_skin_preview_pinch(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.has_method("_on_skin_preview_gui_input"):
		return false
	var preview_model := hud.get("skin_preview_model") as Node3D
	if preview_model == null or not is_instance_valid(preview_model):
		return false
	var rotation_before := preview_model.rotation.y
	var first_press := InputEventScreenTouch.new()
	first_press.index = 0
	first_press.position = Vector2(80.0, 100.0)
	first_press.pressed = true
	hud.call("_on_skin_preview_gui_input", first_press)
	var second_press := InputEventScreenTouch.new()
	second_press.index = 1
	second_press.position = Vector2(180.0, 100.0)
	second_press.pressed = true
	hud.call("_on_skin_preview_gui_input", second_press)
	var spread_drag := InputEventScreenDrag.new()
	spread_drag.index = 1
	spread_drag.position = Vector2(280.0, 100.0)
	spread_drag.relative = Vector2(100.0, 0.0)
	hud.call("_on_skin_preview_gui_input", spread_drag)
	var pinch_changed_zoom := is_equal_approx(float(hud.get("skin_preview_zoom")), 1.15)
	var pinch_preserved_rotation := is_equal_approx(preview_model.rotation.y, rotation_before)
	var first_release := InputEventScreenTouch.new()
	first_release.index = 0
	first_release.pressed = false
	hud.call("_on_skin_preview_gui_input", first_release)
	var second_release := InputEventScreenTouch.new()
	second_release.index = 1
	second_release.pressed = false
	hud.call("_on_skin_preview_gui_input", second_release)
	var remaining_touches: Dictionary = hud.get("skin_preview_touch_points")
	var pinch_state_released := remaining_touches.is_empty() and is_zero_approx(float(hud.get("skin_preview_pinch_distance")))
	if hud.has_method("_reset_skin_preview_view"):
		hud.call("_reset_skin_preview_view")
	return pinch_changed_zoom and pinch_preserved_rotation and pinch_state_released

func _finish_ui_clip(passed: bool) -> void:
	if finished:
		return
	finished = true
	if ui_hud != null and is_instance_valid(ui_hud):
		ui_hud.call("_set_progression_panel_visible", false)
		if ui_hud.has_method("_set_skin_panel_visible"):
			ui_hud.call("_set_skin_panel_visible", false)
	print("UI_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	if not passed:
		push_error("UI progression clip failed to verify category views, live stat output, mod comparisons, armour-vault preview, pinch zoom or manual-inspection orbit lifecycle.")

func _skin_vault_view_is_ready(hud: Node, skin_id: String) -> bool:
	if hud == null or not is_instance_valid(hud):
		return false
	var skin_panel := hud.get("skin_panel") as PanelContainer
	var viewport := hud.get("skin_preview_viewport") as SubViewport
	var preview_model := hud.get("skin_preview_model") as Node3D
	var preview_label := hud.get("skin_preview_label") as Label
	var skin_list := hud.get("skin_list") as VBoxContainer
	if skin_panel == null or viewport == null or preview_model == null or preview_label == null or skin_list == null:
		return false
	var requirement_label := skin_list.get_node_or_null(NodePath("SkinRequirements_" + skin_id)) as Label
	return skin_panel.visible and viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and preview_model.is_inside_tree() and preview_label.text.contains("Genesis Ascendant") and preview_label.text.contains("VERTICAL DRAG / PINCH TO ZOOM") and skin_panel.find_child("SkinPreviewZoomOut", true, false) is Button and skin_panel.find_child("SkinPreviewZoomIn", true, false) is Button and skin_panel.find_child("SkinPreviewReset", true, false) is Button and requirement_label != null and not requirement_label.text.is_empty()

func _begin_visuals_clip() -> void:
	hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null or not hero.has_method("get_visual_damage_telemetry") or not hero.has_method("_trigger_damage_visual_flash") or not hero.has_method("_apply_damage_visual_strength"):
		push_error("Visual clip requires the hero damage-shading telemetry and trigger APIs.")
		_finish_visuals_clip(false)
		return
	visuals_clip_previous_timer = float(hero.get("damage_flash_timer"))
	visuals_clip_previous_strength = float(hero.get("damage_flash_strength"))
	var visual_root := hero.get_node_or_null("HeroVisualRoot") as Node3D
	if visual_root == null or not visual_root.is_visible_in_tree():
		push_error("Visual clip could not find a visible hero visual root.")
		_finish_visuals_clip(false)
		return

	var surface_count := get_tree().get_nodes_in_group("comic_toon_surfaces").size()
	var outline_count := get_tree().get_nodes_in_group("comic_outlines").size()
	var base_telemetry: Dictionary = hero.call("get_visual_damage_telemetry")
	var silhouette_verified := surface_count >= 18 and outline_count == surface_count \
		and int(base_telemetry.get("material_count", 0)) >= 5 \
		and bool(base_telemetry.get("uniforms_match", false))
	print("VISUALS_CLIP_KEYFRAME=01|COMIC_SURFACE_AND_OUTLINE_SILHOUETTE")
	print("VISUALS_CLIP_SILHOUETTE_CHECK=%s|SURFACES=%d|OUTLINES=%d" % ["PASS" if silhouette_verified else "FAIL", surface_count, outline_count])
	if not silhouette_verified:
		_finish_visuals_clip(false)
		return

	hero.call("_trigger_damage_visual_flash")
	var start_telemetry: Dictionary = hero.call("get_visual_damage_telemetry")
	visuals_clip_start_verified = float(start_telemetry.get("flash_strength", 0.0)) >= 0.99 \
		and float(start_telemetry.get("uniform_min", 0.0)) >= 0.99 \
		and bool(start_telemetry.get("uniforms_match", false))
	var damage_surface_count := get_tree().get_nodes_in_group("comic_toon_surfaces").size()
	var damage_outline_count := get_tree().get_nodes_in_group("comic_outlines").size()
	visuals_clip_damage_silhouette_verified = visual_root.is_visible_in_tree() \
		and damage_surface_count == surface_count and damage_outline_count == outline_count \
		and damage_surface_count >= 18 and damage_outline_count == damage_surface_count
	print("VISUALS_CLIP_KEYFRAME=02|DAMAGE_SHADING_PULSE")
	print("VISUALS_CLIP_DAMAGE_START_CHECK=%s" % ["PASS" if visuals_clip_start_verified else "FAIL"])
	print("VISUALS_CLIP_KEYFRAME=02B|DAMAGE_PULSE_SILHOUETTE_RETENTION")
	print("VISUALS_CLIP_DAMAGE_SILHOUETTE_CHECK=%s|SURFACES=%d|OUTLINES=%d" % ["PASS" if visuals_clip_damage_silhouette_verified else "FAIL", damage_surface_count, damage_outline_count])
	if not visuals_clip_start_verified:
		_finish_visuals_clip(false)
		return

	await get_tree().create_timer(0.16).timeout
	if finished:
		return
	var decay_telemetry: Dictionary = hero.call("get_visual_damage_telemetry")
	var decay_strength := float(decay_telemetry.get("flash_strength", 0.0))
	visuals_clip_decay_verified = decay_strength > 0.0 and decay_strength < 0.99 \
		and bool(decay_telemetry.get("uniforms_match", false))
	var decay_surface_count := get_tree().get_nodes_in_group("comic_toon_surfaces").size()
	var decay_outline_count := get_tree().get_nodes_in_group("comic_outlines").size()
	visuals_clip_decay_silhouette_verified = visual_root.is_visible_in_tree() \
		and decay_surface_count == surface_count and decay_outline_count == outline_count \
		and decay_outline_count == decay_surface_count
	print("VISUALS_CLIP_KEYFRAME=03|EASED_DAMAGE_SHADING_DECAY")
	print("VISUALS_CLIP_DAMAGE_DECAY_CHECK=%s|STRENGTH=%.3f" % ["PASS" if visuals_clip_decay_verified else "FAIL", decay_strength])
	print("VISUALS_CLIP_KEYFRAME=03B|DECAY_SILHOUETTE_RETENTION")
	print("VISUALS_CLIP_DECAY_SILHOUETTE_CHECK=%s|SURFACES=%d|OUTLINES=%d" % ["PASS" if visuals_clip_decay_silhouette_verified else "FAIL", decay_surface_count, decay_outline_count])

	var visuals_camera := get_viewport().get_camera_3d()
	var visuals_frame_rect := get_viewport().get_visible_rect()
	var visuals_safe_frame := Rect2(visuals_frame_rect.position + visuals_frame_rect.size * 0.08, visuals_frame_rect.size * 0.84)
	var visuals_hero_target := hero.global_position + Vector3.UP
	var visuals_pose_framing_verified := visuals_camera != null and visual_root.is_visible_in_tree() \
		and absf(visual_root.rotation.x) <= 0.34 and absf(visual_root.rotation.z) <= 0.56 \
		and visuals_camera.fov >= 65.0 and visuals_camera.fov <= 95.0 \
		and not visuals_camera.is_position_behind(visuals_hero_target) \
		and visuals_safe_frame.has_point(visuals_camera.unproject_position(visuals_hero_target))
	print("VISUALS_CLIP_KEYFRAME=03C|ANIMATED_POSE_AND_CAMERA_SAFE_FRAME")
	print("VISUALS_CLIP_POSE_CAMERA_CHECK=%s" % ["PASS" if visuals_pose_framing_verified else "FAIL"])

	await get_tree().create_timer(0.36).timeout
	if finished:
		return
	var clear_telemetry: Dictionary = hero.call("get_visual_damage_telemetry")
	visuals_clip_clear_verified = is_zero_approx(float(clear_telemetry.get("flash_strength", 1.0))) \
		and is_zero_approx(float(clear_telemetry.get("uniform_max", 1.0))) \
		and bool(clear_telemetry.get("uniforms_match", false))
	print("VISUALS_CLIP_KEYFRAME=04|RESTORED_COMIC_TOON_SURFACES")
	print("VISUALS_CLIP_DAMAGE_CLEAR_CHECK=%s" % ["PASS" if visuals_clip_clear_verified else "FAIL"])
	_finish_visuals_clip(silhouette_verified and visuals_clip_start_verified and visuals_clip_damage_silhouette_verified and visuals_clip_decay_verified and visuals_clip_decay_silhouette_verified and visuals_pose_framing_verified and visuals_clip_clear_verified)

func _finish_visuals_clip(passed: bool) -> void:
	if finished:
		return
	finished = true
	if hero != null and is_instance_valid(hero) and hero.has_method("_apply_damage_visual_strength"):
		hero.set("damage_flash_timer", visuals_clip_previous_timer)
		hero.set("damage_flash_strength", visuals_clip_previous_strength)
		hero.call("_apply_damage_visual_strength", visuals_clip_previous_strength)
	print("VISUALS_CLIP_ASSERTIONS=%s|COUNT=6" % ["PASS" if passed else "FAIL"])
	print("VISUALS_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	if not passed:
		push_error("Visual clip failed comic silhouette, outline retention during damage pulse/decay or damage-shading lifecycle checks.")

func _begin_combat_clip() -> void:
	hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null:
		push_error("Combat clip requires the live hero.")
		_finish_combat_clip(false)
		return
	combat_clip_system = hero.get("combat") as Node
	if combat_clip_system == null:
		push_error("Combat clip could not resolve the hero combat system.")
		_finish_combat_clip(false)
		return
	for required_method in ["light_attack", "heavy_attack", "air_juggle_attack", "boost_dash_cancel", "get_status_text", "start_air_slam", "resolve_slam_on_landing"]:
		if not combat_clip_system.has_method(required_method):
			push_error("Combat clip is missing required API: %s" % required_method)
			_finish_combat_clip(false)
			return

	combat_clip_hero_position = hero.global_position
	combat_clip_hero_rotation = hero.global_rotation
	combat_clip_hero_velocity = hero.velocity
	combat_clip_hero_flying = bool(hero.get("flying"))
	combat_clip_hero_physics_enabled = hero.is_physics_processing()
	combat_clip_state_before = {
		"combo_stage": combat_clip_system.get("combo_stage"),
		"combo_window": combat_clip_system.get("combo_window"),
		"light_cooldown": combat_clip_system.get("light_cooldown"),
		"heavy_cooldown": combat_clip_system.get("heavy_cooldown"),
		"air_combo_window": combat_clip_system.get("air_combo_window"),
		"air_combo_count": combat_clip_system.get("air_combo_count"),
		"air_dash_cooldown": combat_clip_system.get("air_dash_cooldown"),
		"dodge_timer": combat_clip_system.get("dodge_timer"),
		"parry_timer": combat_clip_system.get("parry_timer"),
		"rage": combat_clip_system.get("rage"),
		"heavy_charge_active": combat_clip_system.get("heavy_charge_active"),
		"heavy_charge_time": combat_clip_system.get("heavy_charge_time"),
		"slam_pending": combat_clip_system.get("slam_pending")
	}
	combat_clip_skin_system = hero.get_node_or_null("SkinUnlockSystem")
	if combat_clip_skin_system != null:
		combat_clip_skin_actions_before = int(combat_clip_skin_system.get("combat_actions"))
	hero.set_physics_process(false)
	hero.velocity = Vector3.ZERO
	hero.set("flying", false)

	var scene_root := get_tree().current_scene
	if scene_root == null:
		push_error("Combat clip has no active scene root.")
		_finish_combat_clip(false)
		return
	combat_clip_target = TrainingTargetScript.new() as CharacterBody3D
	if combat_clip_target == null:
		push_error("Combat clip could not instantiate its isolated training target.")
		_finish_combat_clip(false)
		return
	combat_clip_target.name = "CombatClipTrainingTarget"
	scene_root.add_child(combat_clip_target)
	await get_tree().process_frame
	if not is_instance_valid(combat_clip_target):
		_finish_combat_clip(false)
		return
	combat_clip_target.global_position = hero.global_position - hero.global_basis.z * 2.4
	combat_clip_target.set("max_health", 240.0)
	combat_clip_target.set("health", 240.0)
	combat_clip_target.set_physics_process(false)
	if not combat_clip_target.is_in_group("training_targets") or hero.global_position.distance_to(combat_clip_target.global_position) > 4.8:
		push_error("Combat clip training target did not enter the expected attack range.")
		_finish_combat_clip(false)
		return

	combat_clip_crater_count_before = get_tree().get_nodes_in_group("combat_slam_craters").size()
	print("COMBAT_CLIP_CHOREOGRAPHY_STARTED")
	var initial_target_health := float(combat_clip_target.get("health"))
	combat_clip_light_one_verified = bool(combat_clip_system.call("light_attack")) \
		and int(combat_clip_system.get("combo_stage")) == 1 \
		and float(combat_clip_target.get("health")) < initial_target_health
	print("COMBAT_CLIP_KEYFRAME=01|LIGHT_COMBO_ENTRY")
	print("COMBAT_CLIP_LIGHT_ENTRY_CHECK=%s" % ["PASS" if combat_clip_light_one_verified else "FAIL"])
	if not combat_clip_light_one_verified:
		_finish_combat_clip(false)
		return

	await get_tree().create_timer(0.26).timeout
	if finished or not is_instance_valid(combat_clip_target):
		return
	var health_after_first_light := float(combat_clip_target.get("health"))
	combat_clip_light_two_verified = bool(combat_clip_system.call("light_attack")) \
		and int(combat_clip_system.get("combo_stage")) == 2 \
		and float(combat_clip_target.get("health")) < health_after_first_light
	print("COMBAT_CLIP_KEYFRAME=02|LIGHT_TO_MEDIUM_COMBO")
	print("COMBAT_CLIP_MEDIUM_COMBO_CHECK=%s" % ["PASS" if combat_clip_light_two_verified else "FAIL"])
	if not combat_clip_light_two_verified:
		_finish_combat_clip(false)
		return

	await get_tree().create_timer(0.12).timeout
	if finished or not is_instance_valid(combat_clip_target):
		return
	combat_clip_launcher_verified = bool(combat_clip_system.call("heavy_attack")) \
		and float(combat_clip_system.get("air_combo_window")) > 1.0 \
		and hero.velocity.y >= 7.8
	print("COMBAT_CLIP_KEYFRAME=03|GEYSER_LAUNCHER")
	print("COMBAT_CLIP_GEYSER_LAUNCH_CHECK=%s|VERTICAL_SPEED=%.2f" % ["PASS" if combat_clip_launcher_verified else "FAIL", hero.velocity.y])
	if not combat_clip_launcher_verified:
		_finish_combat_clip(false)
		return

	await get_tree().create_timer(0.12).timeout
	if finished or not is_instance_valid(combat_clip_target):
		return
	var health_before_juggle := float(combat_clip_target.get("health"))
	combat_clip_juggle_verified = bool(combat_clip_system.call("air_juggle_attack")) \
		and int(combat_clip_system.get("air_combo_count")) == 1 \
		and float(combat_clip_target.get("health")) < health_before_juggle
	print("COMBAT_CLIP_KEYFRAME=04|AERIAL_JUGGLE")
	print("COMBAT_CLIP_AIR_JUGGLE_CHECK=%s" % ["PASS" if combat_clip_juggle_verified else "FAIL"])
	if not combat_clip_juggle_verified:
		_finish_combat_clip(false)
		return

	await get_tree().create_timer(0.12).timeout
	if finished or not is_instance_valid(combat_clip_target):
		return
	combat_clip_dash_verified = bool(combat_clip_system.call("boost_dash_cancel")) \
		and Vector2(hero.velocity.x, hero.velocity.z).length() >= 17.9 \
		and float(combat_clip_system.get("air_combo_window")) > 0.0
	combat_clip_damage_verified = initial_target_health - float(combat_clip_target.get("health")) >= 60.0
	var status_text := str(combat_clip_system.call("get_status_text"))
	var active_camera := get_viewport().get_camera_3d()
	if active_camera != null:
		var viewport_rect := get_viewport().get_visible_rect()
		var safe_frame := Rect2(viewport_rect.position + viewport_rect.size * 0.04, viewport_rect.size * 0.92)
		var hero_target := hero.global_position + Vector3.UP
		var enemy_target := combat_clip_target.global_position + Vector3.UP
		combat_clip_camera_verified = active_camera.fov >= 65.0 and active_camera.fov <= 95.0 \
			and not active_camera.is_position_behind(hero_target) \
			and not active_camera.is_position_behind(enemy_target) \
			and safe_frame.has_point(active_camera.unproject_position(hero_target)) \
			and safe_frame.has_point(active_camera.unproject_position(enemy_target)) \
			and status_text.contains("AIR 1") and combat_clip_target.is_visible_in_tree()
	print("COMBAT_CLIP_KEYFRAME=05|BOOST_DASH_CANCEL_AND_HERO_ENEMY_FRAMING")
	print("COMBAT_CLIP_DASH_CANCEL_CHECK=%s" % ["PASS" if combat_clip_dash_verified else "FAIL"])
	print("COMBAT_CLIP_TARGET_DAMAGE_CHECK=%s" % ["PASS" if combat_clip_damage_verified else "FAIL"])
	print("COMBAT_CLIP_CAMERA_HUD_FRAME_CHECK=%s" % ["PASS" if combat_clip_camera_verified else "FAIL"])

	var combat_visual_root := hero.get_node_or_null("HeroVisualRoot") as Node3D
	var hero_pose_readable := combat_visual_root != null and combat_visual_root.is_visible_in_tree() \
		and absf(combat_visual_root.rotation.x) <= 0.34 and absf(combat_visual_root.rotation.z) <= 0.56
	var target_meshes := combat_clip_target.find_children("*", "MeshInstance3D", true, false)
	var target_silhouette_readable := false
	for target_mesh_value in target_meshes:
		var target_mesh := target_mesh_value as MeshInstance3D
		if target_mesh != null and target_mesh.mesh != null and target_mesh.is_visible_in_tree():
			target_silhouette_readable = true
			break
	combat_clip_visual_readability_verified = hero_pose_readable and target_silhouette_readable \
		and combat_clip_camera_verified and status_text.contains("AIR 1")
	print("COMBAT_CLIP_KEYFRAME=05B|POSE_SILHOUETTE_AND_IMPACT_FRAMING")
	print("COMBAT_CLIP_POSE_SILHOUETTE_CHECK=%s" % ["PASS" if hero_pose_readable and target_silhouette_readable else "FAIL"])
	print("COMBAT_CLIP_VISUAL_READABILITY_CHECK=%s" % ["PASS" if combat_clip_visual_readability_verified else "FAIL"])

	var slam_health_before := float(combat_clip_target.get("health"))
	# Isolate this cancellation check from the preceding launcher cooldown.
	combat_clip_system.set("heavy_cooldown", 0.0)
	var charge_started := bool(combat_clip_system.call("begin_heavy_charge"))
	combat_clip_system.set("heavy_charge_time", 0.9)
	hero.set("flying", true)
	combat_clip_slam_start_verified = bool(combat_clip_system.call("start_air_slam")) \
		and bool(combat_clip_system.get("slam_pending")) \
		and not bool(hero.get("flying")) \
		and float(hero.velocity.y) <= -34.0
	combat_clip_slam_charge_cancel_verified = charge_started and not bool(combat_clip_system.get("heavy_charge_active")) and is_zero_approx(float(combat_clip_system.get("heavy_charge_time")))
	print("COMBAT_CLIP_SLAM_CHARGE_CANCEL_CHECK=%s" % ["PASS" if combat_clip_slam_charge_cancel_verified else "FAIL"])
	print("COMBAT_CLIP_KEYFRAME=06|DOWNWARD_HEAVY_SPIKE")
	print("COMBAT_CLIP_SLAM_START_CHECK=%s|VERTICAL_SPEED=%.2f" % ["PASS" if combat_clip_slam_start_verified else "FAIL", hero.velocity.y])
	if not combat_clip_slam_start_verified:
		_finish_combat_clip(false)
		return

	combat_clip_system.call("resolve_slam_on_landing")
	combat_clip_slam_damage_verified = float(combat_clip_target.get("health")) < slam_health_before
	combat_clip_landing_bounce_verified = not bool(combat_clip_system.get("slam_pending")) and float(hero.velocity.y) >= 8.5
	var crater_nodes := get_tree().get_nodes_in_group("combat_slam_craters")
	combat_clip_slam_crater_verified = crater_nodes.size() > combat_clip_crater_count_before
	if combat_clip_slam_crater_verified:
		var candidate_crater := crater_nodes[crater_nodes.size() - 1] as Node3D
		if candidate_crater != null and candidate_crater.name == "CombatSlamCrater":
			combat_clip_spawned_crater = candidate_crater
		else:
			combat_clip_slam_crater_verified = false
	await get_tree().create_timer(0.16).timeout
	if finished or not is_instance_valid(combat_clip_target):
		return
	combat_clip_slam_crater_verified = combat_clip_slam_crater_verified \
		and is_instance_valid(combat_clip_spawned_crater) and combat_clip_spawned_crater.is_visible_in_tree()
	print("COMBAT_CLIP_KEYFRAME=07|LANDING_CRATER_AND_BOUNCE")
	print("COMBAT_CLIP_SLAM_DAMAGE_CHECK=%s" % ["PASS" if combat_clip_slam_damage_verified else "FAIL"])
	print("COMBAT_CLIP_CRATER_SPAWN_CHECK=%s" % ["PASS" if combat_clip_slam_crater_verified else "FAIL"])
	print("COMBAT_CLIP_LANDING_BOUNCE_CHECK=%s|VERTICAL_SPEED=%.2f" % ["PASS" if combat_clip_landing_bounce_verified else "FAIL", hero.velocity.y])

	var passed := combat_clip_light_one_verified and combat_clip_light_two_verified \
		and combat_clip_launcher_verified and combat_clip_juggle_verified \
		and combat_clip_dash_verified and combat_clip_damage_verified and combat_clip_camera_verified \
		and combat_clip_slam_start_verified and combat_clip_slam_charge_cancel_verified \
		and combat_clip_slam_damage_verified \
		and combat_clip_slam_crater_verified and combat_clip_landing_bounce_verified \
		and combat_clip_visual_readability_verified
	_finish_combat_clip(passed)

func _finish_combat_clip(passed: bool) -> void:
	if finished:
		return
	finished = true
	if is_instance_valid(combat_clip_target):
		combat_clip_target.queue_free()
	if is_instance_valid(combat_clip_spawned_crater):
		combat_clip_spawned_crater.queue_free()
	if combat_clip_system != null and is_instance_valid(combat_clip_system):
		for key in combat_clip_state_before:
			combat_clip_system.set(key, combat_clip_state_before[key])
	if combat_clip_skin_system != null and is_instance_valid(combat_clip_skin_system):
		combat_clip_skin_system.set("combat_actions", combat_clip_skin_actions_before)
	if hero != null and is_instance_valid(hero):
		hero.global_position = combat_clip_hero_position
		hero.global_rotation = combat_clip_hero_rotation
		hero.velocity = combat_clip_hero_velocity
		hero.set("flying", combat_clip_hero_flying)
		hero.set_physics_process(combat_clip_hero_physics_enabled)
	print("COMBAT_CLIP_ASSERTIONS=%s|COUNT=13" % ["PASS" if passed else "FAIL"])
	print("COMBAT_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	if not passed:
		push_error("Combat clip failed the combo, launcher, juggle, dash cancel, slam damage, crater or landing-bounce sequence.")

func _begin_boss_clip() -> void:
	hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	boss_manager = get_tree().get_first_node_in_group("campaign_boss_manager")
	campaign = get_tree().get_first_node_in_group("campaign_director")
	if hero == null or boss_manager == null or campaign == null:
		push_error("Boss clip director requires the live hero, campaign and boss manager.")
		_finish_boss_clip(false)
		return
	if not boss_manager.has_method("start_encounter") or not boss_manager.has_method("abort_encounter") or not campaign.has_method("get_save_data") or not campaign.has_method("load_save_data"):
		push_error("Boss clip director is missing checkpoint or encounter APIs.")
		_finish_boss_clip(false)
		return

	var saved_data: Variant = campaign.call("get_save_data")
	if typeof(saved_data) != TYPE_DICTIONARY:
		push_error("Boss clip director could not snapshot campaign state.")
		_finish_boss_clip(false)
		return
	campaign_state_before_capture = saved_data.duplicate(true)
	var qa_state: Dictionary = campaign_state_before_capture.duplicate(true)
	qa_state["boss_phase_checkpoint"] = 0
	qa_state["boss_defeated"] = false
	boss_manager.call("abort_encounter")
	campaign.call("load_save_data", qa_state)
	await get_tree().process_frame

	var encounter_started: bool = boss_manager.call("start_encounter", true)
	boss = boss_manager.call("get_boss") as CharacterBody3D
	if not encounter_started or boss == null:
		push_error("Boss clip director could not create the finale boss.")
		_finish_boss_clip(false)
		return
	hero.set_physics_process(true)
	start_position = hero.global_position
	boss_damage_phase = 1
	print("BOSS_CLIP_CHOREOGRAPHY_STARTED")
	boss_phase_one_verified = _verify_boss_phase_profile(1)
	if not boss_phase_one_verified:
		_finish_boss_clip(false)
		return
	print("BOSS_CLIP_KEYFRAME=01|OPENING_ASSAULT")

func _verify_boss_phase_profile(expected_phase: int) -> bool:
	if boss == null or not is_instance_valid(boss) or expected_phase < 1 or expected_phase > 3:
		print("BOSS_CLIP_PROFILE_CHECK=%d|FAIL" % expected_phase)
		return false

	var expected_radius := 5.2
	var expected_damage := 30.0
	var expected_speed := 3.25
	var expected_windup := 1.1
	var expected_cooldown := 2.8
	match expected_phase:
		2:
			expected_radius = 6.4
			expected_damage = 26.0
			expected_speed = 4.0
			expected_windup = 0.95
			expected_cooldown = 2.3
		3:
			expected_radius = 7.4
			expected_damage = 38.0
			expected_speed = 4.8
			expected_windup = 0.72
			expected_cooldown = 1.75

	var warning_ring := boss.get("telegraph_ring") as MeshInstance3D
	var health_label := boss.get("boss_health_label") as Label3D
	var ring_valid := warning_ring != null and warning_ring.mesh is TorusMesh
	if ring_valid:
		var ring_mesh := warning_ring.mesh as TorusMesh
		ring_valid = is_equal_approx(ring_mesh.inner_radius, expected_radius - 0.85) and is_equal_approx(ring_mesh.outer_radius, expected_radius - 0.62)
	var label_valid := health_label != null and health_label.text.contains("PHASE %d" % expected_phase)
	var phase_camera := get_viewport().get_camera_3d()
	var phase_viewport := get_viewport().get_visible_rect()
	var phase_safe_frame := Rect2(phase_viewport.position + phase_viewport.size * 0.06, phase_viewport.size * 0.88)
	var boss_focus := boss.global_position + Vector3.UP
	var hero_focus := hero.global_position + Vector3.UP if hero != null else Vector3.ZERO
	var boss_mesh_visible := false
	for mesh_value in boss.find_children("*", "MeshInstance3D", true, false):
		var phase_mesh := mesh_value as MeshInstance3D
		if phase_mesh != null and phase_mesh.mesh != null and phase_mesh.is_visible_in_tree():
			boss_mesh_visible = true
			break
	var phase_silhouette_framing_valid := phase_camera != null and boss_mesh_visible and hero != null \
		and not phase_camera.is_position_behind(boss_focus) and not phase_camera.is_position_behind(hero_focus) \
		and phase_safe_frame.has_point(phase_camera.unproject_position(boss_focus)) \
		and phase_safe_frame.has_point(phase_camera.unproject_position(hero_focus))
	print("BOSS_CLIP_PHASE_SILHOUETTE_FRAME_CHECK=%d|%s" % [expected_phase, "PASS" if phase_silhouette_framing_valid else "FAIL"])
	var expected_damage_level := expected_phase - 1
	var damage_visual_valid := int(boss.get("boss_damage_level")) == expected_damage_level
	var transition_count_valid := boss_manager != null and boss_manager.has_method("get_phase_transition_count") and int(boss_manager.call("get_phase_transition_count")) == expected_damage_level
	var vfx_pool := get_tree().get_first_node_in_group("vfx_pool")
	var vfx_pool_ready := vfx_pool != null and vfx_pool.has_method("get_pre_warmed_instance_count") and int(vfx_pool.call("get_pre_warmed_instance_count")) >= 40
	var phase_vfx_spawned := expected_phase <= 1 or (vfx_pool != null and vfx_pool.has_method("get_spawn_count") and int(vfx_pool.call("get_spawn_count")) > 0)
	var vfx_check_passed := vfx_pool_ready and phase_vfx_spawned
	print("BOSS_CLIP_VFX_CHECK=%d|%s" % [expected_phase, "PASS" if vfx_check_passed else "FAIL"])
	var passed := int(boss.get("boss_phase")) == expected_phase \
		and is_equal_approx(float(boss.get("boss_attack_radius")), expected_radius) \
		and is_equal_approx(float(boss.get("attack_damage")), expected_damage) \
		and is_equal_approx(float(boss.get("move_speed")), expected_speed) \
		and is_equal_approx(float(boss.get("attack_windup")), expected_windup) \
		and is_equal_approx(float(boss.get("attack_cooldown_duration")), expected_cooldown) \
		and ring_valid and label_valid and phase_silhouette_framing_valid and damage_visual_valid and transition_count_valid and vfx_check_passed
	print("BOSS_CLIP_PROFILE_CHECK=%d|%s" % [expected_phase, "PASS" if passed else "FAIL"])
	if not passed:
		push_error("Boss clip phase %d did not match its expected combat and telegraph profile." % expected_phase)
	return passed

func _process(delta: float) -> void:
	if capture_mode == "world":
		return
	if capture_mode == "flight":
		_process_flight_clip(delta)
		return
	if capture_mode == "controller":
		_process_controller_clip(delta)
		return
	if capture_mode == "save":
		_process_save_clip(delta)
		return
	if finished:
		return
	if capture_mode == "ui":
		if ui_clip_ready:
			_process_ui_clip(delta)
		return
	if capture_mode == "boss":
		_process_boss_clip(delta)
		return
	if capture_mode == "combat":
		return
	if capture_mode == "visuals":
		return
	if hero == null:
		return
	elapsed += delta
	if elapsed >= 0.5 and elapsed < 7.5:
		if not started:
			started = true
			print("CLIP_A_CHOREOGRAPHY_STARTED")
		Input.action_press("move_forward")
		Input.action_press("boost")
	else:
		Input.action_release("move_forward")
		Input.action_release("boost")

	if elapsed >= 9.5:
		finished = true
		var displacement := Vector2(
			hero.global_position.x - start_position.x,
			hero.global_position.z - start_position.z
		).length()
		var passed := displacement >= MOVEMENT_MIN_METERS
		print("CLIP_A_MOVEMENT_METERS=%.3f" % displacement)
		print("CLIP_A_MOVEMENT_CHECK=%s" % ["PASS" if passed else "FAIL"])
		if not passed:
			push_error("Clip A failed movement verification: %.3fm < %.3fm" % [displacement, MOVEMENT_MIN_METERS])

func _process_boss_clip(delta: float) -> void:
	if boss_manager == null or boss == null or not is_instance_valid(boss):
		_finish_boss_clip(false)
		return
	elapsed += delta
	if elapsed >= 2.6 and boss_damage_phase < 2:
		boss.call("take_damage", 130.0, Vector3.ZERO)
		boss_damage_phase = 2
		boss_phase_two_verified = _verify_boss_phase_profile(2)
		if not boss_phase_two_verified:
			_finish_boss_clip(false)
			return
		print("BOSS_CLIP_KEYFRAME=02|ESCALATION_DAMAGE_BURST")
	if elapsed >= 5.4 and boss_damage_phase < 3:
		boss.call("take_damage", 130.0, Vector3.ZERO)
		boss_damage_phase = 3
		boss_phase_three_verified = _verify_boss_phase_profile(3)
		if not boss_phase_three_verified:
			_finish_boss_clip(false)
			return
		print("BOSS_CLIP_KEYFRAME=03|FINAL_DESPERATION_DAMAGE_BURST")
	if elapsed >= 7.5 and not boss_telegraph_started:
		boss_telegraph_started = true
		boss.set("telegraph_timer", float(boss.get("attack_windup")))
	if boss_telegraph_started and not boss_telegraph_verified and elapsed >= 7.7:
		var warning_ring := boss.get("telegraph_ring") as MeshInstance3D
		boss_telegraph_verified = _verify_boss_telegraph_framing(warning_ring)
		print("BOSS_CLIP_TELEGRAPH_FRAME_CHECK=%s" % ["PASS" if boss_telegraph_verified else "FAIL"])
		print("BOSS_CLIP_TELEGRAPH_CHECK=%s" % ["PASS" if boss_telegraph_verified else "FAIL"])
		if not boss_telegraph_verified:
			_finish_boss_clip(false)
			return
		print("BOSS_CLIP_KEYFRAME=04|FINAL_TELEGRAPH")
	if elapsed >= 9.0:
		_finish_boss_clip(boss_phase_one_verified and boss_phase_two_verified and boss_phase_three_verified and boss_telegraph_verified and boss_damage_phase == 3 and int(boss_manager.call("get_current_phase")) == 3)

func _verify_boss_telegraph_framing(warning_ring: MeshInstance3D) -> bool:
	if boss == null or warning_ring == null or not is_instance_valid(warning_ring):
		return false
	var active_camera := get_viewport().get_camera_3d()
	var warning_mesh := warning_ring.mesh as TorusMesh
	if active_camera == null or warning_mesh == null:
		return false
	var telegraph_remaining := float(boss.get("telegraph_timer"))
	var telegraph_windup := float(boss.get("attack_windup"))
	var screen_position := active_camera.unproject_position(warning_ring.global_position)
	var viewport_rect := get_viewport().get_visible_rect()
	var safe_frame := Rect2(viewport_rect.position + viewport_rect.size * 0.04, viewport_rect.size * 0.92)
	var warning_material: Material = warning_ring.get_active_material(0)
	if warning_material == null:
		warning_material = warning_ring.material_override
	var warning_standard_material := warning_material as StandardMaterial3D
	var warning_color := warning_standard_material.albedo_color if warning_standard_material != null else Color.TRANSPARENT
	var visible_warning := warning_ring.is_visible_in_tree() and warning_standard_material != null and warning_color.a >= 0.5
	var red_warning_readable := warning_color.r >= 0.85 and warning_color.g <= 0.35 and warning_color.b <= 0.2
	var readable_shape := warning_mesh.outer_radius > warning_mesh.inner_radius and warning_mesh.inner_radius > 0.0
	var active_countdown := telegraph_remaining > 0.0 and telegraph_remaining <= telegraph_windup + 0.05
	var on_screen := not active_camera.is_position_behind(warning_ring.global_position) and safe_frame.has_point(screen_position)
	var boss_label := boss.get("boss_health_label") as Label3D
	var boss_label_on_screen := boss_label != null and boss_label.is_visible_in_tree() and safe_frame.has_point(active_camera.unproject_position(boss_label.global_position))
	print("BOSS_CLIP_TELEGRAPH_RED_WARNING_CHECK=%s" % ["PASS" if red_warning_readable and visible_warning else "FAIL"])
	print("BOSS_CLIP_PHASE_LABEL_FRAME_CHECK=%s" % ["PASS" if boss_label_on_screen else "FAIL"])
	return visible_warning and red_warning_readable and readable_shape and active_countdown and on_screen and boss_label_on_screen

func _finish_boss_clip(passed: bool) -> void:
	if finished:
		return
	finished = true
	print("BOSS_CLIP_PHASE_CHECK=%s" % ["PASS" if passed else "FAIL"])
	if boss_manager != null and is_instance_valid(boss_manager):
		boss_manager.call("abort_encounter")
	if campaign != null and is_instance_valid(campaign) and not campaign_state_before_capture.is_empty():
		campaign.call("load_save_data", campaign_state_before_capture)
	print("BOSS_CLIP_RESULT=%s" % ["PASS" if passed else "FAIL"])
	if not passed:
		push_error("Boss clip failed to reach the final campaign phase.")


func _progression_view_is_single(hud: Node, category: String) -> bool:
	var list := hud.get("progression_list") as VBoxContainer
	var tabs := hud.get("progression_tabs") as HBoxContainer
	var summary := hud.get("progression_summary") as Label
	if list == null or tabs == null or summary == null:
		return false
	var expected_name := "SuitModsSection" if category == "SUIT_MODS" else "SkillTree_" + category.to_lower()
	if list.get_node_or_null(NodePath(expected_name)) == null:
		return false
	var section_count := 0
	for child in list.get_children():
		var child_name := str(child.name)
		if child_name == "SuitModsSection" or child_name.begins_with("SkillTree_"):
			section_count += 1
	if section_count != 1:
		return false
	if category == "SUIT_MODS":
		var mods_tab := tabs.get_node_or_null("ProgressionTab_SUIT_MODS") as Button
		return mods_tab != null and mods_tab.text.begins_with("MODS") and summary.text.begins_with("SUIT MODS |")
	var counts_value: Variant = hud.call("_get_progression_skill_counts", category)
	if typeof(counts_value) != TYPE_VECTOR2I:
		return false
	var counts: Vector2i = counts_value
	var tab := tabs.get_node_or_null(NodePath("ProgressionTab_" + category)) as Button
	var short_name := "RES" if category == "RESILIENCE" else category
	var expected_label := "%s %d/%d" % [short_name, counts.x, counts.y]
	return tab != null and tab.text == expected_label and summary.text.begins_with(category + " TREE |")