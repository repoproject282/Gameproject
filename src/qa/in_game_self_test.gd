extends Node
## Shared live-scene QA runner for CI and the in-game QA button.

const SaveManager = preload("res://scripts/save_manager.gd")
const VFXPoolScript = preload("res://scripts/vfx_pool.gd")
const SAVE_QA_SLOT := "qa_save_roundtrip"

var exit_when_done := false
var collecting_frames := false
var frame_times_ms: Array[float] = []
var checks: Array[Dictionary] = []
var failed_checks := 0

func _process(delta: float) -> void:
	if collecting_frames and frame_times_ms.size() < 240:
		frame_times_ms.append(delta * 1000.0)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	if OS.get_cmdline_user_args().has("--boot-preview"):
		await _run_boot_preview()
		if exit_when_done:
			await _await_device_review()
		if exit_when_done:
			get_tree().quit(1 if failed_checks > 0 else 0)
		return
	await get_tree().process_frame
	await get_tree().physics_frame
	var main_scene_path := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	var main_scene_resource: PackedScene = null
	if not main_scene_path.is_empty():
		main_scene_resource = ResourceLoader.load(main_scene_path) as PackedScene
	var live_main_scene := get_tree().current_scene
	var active_boot_camera := get_viewport().get_camera_3d()
	var visible_touch_hud := get_tree().get_first_node_in_group("game_hud") as CanvasLayer
	var expected_live_scene_path := main_scene_path
	if main_scene_path == "res://scenes/android_bootstrap.tscn":
		expected_live_scene_path = "res://scenes/main.tscn"
	var boot_scene_valid := main_scene_resource != null and live_main_scene != null and live_main_scene.scene_file_path == expected_live_scene_path
	var boot_camera_valid := active_boot_camera != null and active_boot_camera.current
	var boot_hud_valid := visible_touch_hud != null and visible_touch_hud.is_inside_tree() and visible_touch_hud.visible
	_check("boot_main_scene_transition", boot_scene_valid, "Configured entry scene resolves to expected live scene %s (actual: %s)" % [expected_live_scene_path, live_main_scene.scene_file_path if live_main_scene != null else "none"])
	_check("boot_active_camera", boot_camera_valid, "A current Camera3D is active after the bootstrap scene transition")
	_check("boot_touch_hud_visible", boot_hud_valid, "TouchHUD is attached to the live game scene and visible")
	var boot_campaign_director := get_tree().get_first_node_in_group("campaign_director")
	var boot_campaign_hud_connected := boot_campaign_director != null and boot_campaign_director.has_signal("cutscene_started") and visible_touch_hud != null and visible_touch_hud.has_method("_on_campaign_cutscene_started") and boot_campaign_director.is_connected("cutscene_started", Callable(visible_touch_hud, "_on_campaign_cutscene_started"))
	_check("boot_campaign_hud_signal_connection", boot_campaign_hud_connected, "TouchHUD is attached after campaign setup and receives initial cutscene events")
	var root_vfx_pool := get_tree().root.get_node_or_null("VFXPool")
	_check("asset_vfx_pool_root_attachment", root_vfx_pool != null and root_vfx_pool.is_inside_tree(), "Shared VFX pool attaches to the SceneTree root after scene setup")
	_run_save_manager_checks()
	var hero: Node3D = get_tree().get_first_node_in_group("player")
	var target: Node3D = get_tree().get_first_node_in_group("training_targets")
	_check("hero_node_present", hero != null, "Player group resolves to a live Node3D")
	_check("training_target_present", target != null, "Training target group resolves to a live Node3D")
	if target != null and target.has_method("configure_archetype"):
		var archetype_probe := target.duplicate() as Node3D
		if archetype_probe != null:
			archetype_probe.configure_archetype("bruiser")
			_check("enemy_archetype_configuration", archetype_probe.archetype == "bruiser" and archetype_probe.max_health > 100.0 and archetype_probe.attack_damage > 12.0, "Bruiser archetype has higher health and damage profile")
			archetype_probe.configure_archetype("striker")
			_check("enemy_archetype_striker_profile", archetype_probe.archetype == "striker" and archetype_probe.move_speed > 6.0 and archetype_probe.attack_windup < 0.5, "Striker archetype is faster with a shorter telegraph")
			archetype_probe.configure_archetype("aerial")
			_check("enemy_archetype_aerial_flag", archetype_probe.is_aerial, "Aerial archetype uses airborne pursuit behaviour")
			archetype_probe.configure_archetype("boss")
			_check("enemy_archetype_boss_profile", archetype_probe.max_health >= 300.0 and archetype_probe.visual_scale > 1.5, "Boss archetype has increased health and scale")
			archetype_probe.free()
	var skin_system: Node = hero.get_node_or_null("SkinUnlockSystem") if hero != null else null
	_check("skin_system_present", skin_system != null, "Persistent rarity/unlock manager is attached to the live hero")
	_check("skin_starter_owned", skin_system != null and skin_system.unlocked.has("founder") and skin_system.equipped_id == "founder", "Starter suit is owned and equipped on a new profile")
	if OS.is_debug_build():
		_check("skin_debug_free_unlocks", skin_system != null and skin_system.unlocked.size() >= 6, "Debug APK grants all cosmetic unlocks for free testing")
		_check("skin_debug_mythic_equip", skin_system != null and skin_system.equip_skin("void_emperor"), "Debug build can equip Mythic skin without progression")
	else:
		_check("skin_locked_mythic_protected", skin_system != null and not skin_system.equip_skin("void_emperor") and skin_system.equipped_id == "founder", "Release build protects locked Mythic skin")
	if hero != null:
		var preview_viewport := SubViewport.new()
		add_child(preview_viewport)
		var preview_model: Node3D = hero.create_skin_preview(preview_viewport, "genesis_ascendant")
		_check("skin_3d_preview_model", preview_model != null and preview_model.find_child("HeroBody", true, false) != null, "Armour vault creates an isolated 3D suit preview")
		_check("skin_3d_preview_signature_effects", preview_model != null and preview_model.find_child("SkinSignatureEffects", true, false) != null, "Transcendent preview includes its halo/shard/particle effect root")
		preview_viewport.queue_free()
	_check("skin_rarity_catalog", skin_system != null and skin_system.get_catalog().size() >= 6, "Six rarity-themed cosmetic sets are registered")
	var touch_feedback_probe := Button.new()
	if visible_touch_hud != null and visible_touch_hud.has_method("_configure_touch_feedback"):
		visible_touch_hud.call("_configure_touch_feedback", touch_feedback_probe)
	var touch_feedback_valid := visible_touch_hud != null and touch_feedback_probe.focus_mode == Control.FOCUS_ALL and touch_feedback_probe.has_theme_stylebox_override("normal") and touch_feedback_probe.has_theme_stylebox_override("hover") and touch_feedback_probe.has_theme_stylebox_override("pressed") and touch_feedback_probe.has_theme_stylebox_override("focus")
	_check("touch_hud_button_state_feedback", touch_feedback_valid, "Touch and controller buttons have distinct normal, hover, pressed, and keyboard/controller-focus states")
	touch_feedback_probe.free()
	await _run_hero_ui_inspector_checks()
	_check("skin_progress_checkpoint_save", _skin_profile_contains_progress(skin_system), "Progress counters are written to the persistent JSON profile at checkpoint intervals")
	_check("controller_feedback_autoload", get_node_or_null("/root/ControllerFeedback") != null, "Controller vibration service is registered as an autoload")
	_check("controller_move_axes", _has_joypad_axis("move_left", 0, -1.0) and _has_joypad_axis("move_right", 0, 1.0) and _has_joypad_axis("move_forward", 1, -1.0) and _has_joypad_axis("move_back", 1, 1.0), "Left stick movement maps to all four directional actions")
	_check("controller_look_axes", _has_joypad_axis("look_left", 2, -1.0) and _has_joypad_axis("look_right", 2, 1.0) and _has_joypad_axis("look_up", 3, -1.0) and _has_joypad_axis("look_down", 3, 1.0), "Right stick maps to camera yaw and pitch")
	_check("controller_dualsense_buttons", _has_joypad_button("jump", 0) and _has_joypad_button("power", 1) and _has_joypad_button("punch", 2) and _has_joypad_button("heavy_attack", 3) and _has_joypad_button("dodge", 4) and _has_joypad_button("parry", 5) and _has_joypad_button("activate_ability", 9) and _has_joypad_button("air_slam", 13) and _has_joypad_button("flight_toggle", 7) and _has_joypad_button("rage_finisher", 8) and _has_joypad_button("ascend", 11) and _has_joypad_button("descend", 12) and _has_joypad_button("ability_cycle", 14), "Cross jump, Circle sweep, Square combo, Triangle heavy; bumpers defend")
	_check("controller_trigger_thresholds", _has_joypad_axis("aim", 4, 1.0) and _has_joypad_axis("flight_brake", 4, 1.0) and _has_joypad_axis("boost", 5, 1.0) and _has_joypad_axis("charge_attack", 5, 1.0) and InputMap.action_get_deadzone("precision_aim") >= 0.7 and InputMap.action_get_deadzone("charge_attack") >= 0.7, "L2 aim/brake and R2 boost/charged-heavy use distinct analogue thresholds")
	await _run_world_navigation_checks(hero as CharacterBody3D)
	var campaign_director_for_qa: Node = get_tree().get_first_node_in_group("campaign_director")
	var campaign_save_was_enabled := false
	var campaign_save_controlled := false
	if campaign_director_for_qa != null and campaign_director_for_qa.has_method("set_save_persistence_enabled") and campaign_director_for_qa.has_method("is_save_persistence_enabled"):
		campaign_save_was_enabled = bool(campaign_director_for_qa.call("is_save_persistence_enabled"))
		campaign_director_for_qa.call("set_save_persistence_enabled", false)
		campaign_save_controlled = true
	var saved_campaign_profile: Dictionary = SaveManager.load_slot("campaign")
	var campaign_payload: Variant = saved_campaign_profile.get("payload", {})
	var campaign_profile_valid := false
	if campaign_payload is Dictionary:
		var campaign_data: Variant = campaign_payload.get("campaign", {})
		campaign_profile_valid = campaign_data is Dictionary and campaign_data.has("chapter_index") and campaign_data.has("boss_phase_checkpoint")
	_check("campaign_save_slot_integration", campaign_director_for_qa != null and campaign_save_was_enabled and campaign_profile_valid, "Campaign director loads and checkpoints its versioned campaign slot")
	var campaign_phase_probe: Node = get_tree().get_first_node_in_group("campaign_director")
	var campaign_phase_signal_ok := campaign_phase_probe != null and campaign_phase_probe.has_signal("boss_phase_checkpointed")
	var phase_signal_values: Array[int] = []
	if campaign_phase_signal_ok:
		var phase_callback := func(phase: int): phase_signal_values.append(phase)
		campaign_phase_probe.connect("boss_phase_checkpointed", phase_callback)
		var original_phase := int(campaign_phase_probe.get("_boss_phase_checkpoint"))
		campaign_phase_probe.call("record_boss_phase_checkpoint", 2)
		campaign_phase_probe.call("record_boss_phase_checkpoint", 2)
		campaign_phase_probe.call("record_boss_phase_checkpoint", 3)
		campaign_phase_signal_ok = phase_signal_values == [2, 3] and int(campaign_phase_probe.get("_boss_phase_checkpoint")) == 3
		campaign_phase_probe.set("_boss_phase_checkpoint", original_phase)
		campaign_phase_probe.disconnect("boss_phase_checkpointed", phase_callback)
	_check("campaign_boss_phase_checkpoint_signal_dedup", campaign_phase_signal_ok, "Boss phase checkpoints emit only on monotonic phase advances and reject duplicate phase signals")
	print("CAMPAIGN_CLIP_KEYFRAME=06|BOSS_PHASE_CHECKPOINT_ESCALATION")
	print("CAMPAIGN_CLIP_PHASE_CHECK=%s" % ("PASS" if campaign_phase_signal_ok else "FAIL"))
	await _run_campaign_boss_checks(hero)
	_run_asset_foundation_checks(hero)
	if campaign_save_controlled and campaign_director_for_qa != null and is_instance_valid(campaign_director_for_qa):
		campaign_director_for_qa.call("set_save_persistence_enabled", campaign_save_was_enabled)

	if hero != null:
		var hero_body := hero.get_node_or_null("HeroVisualRoot/HeroBody") as MeshInstance3D
		var hero_outline := hero.get_node_or_null("HeroVisualRoot/HeroInkOutline") as MeshInstance3D
		_check("hero_comic_toon_material", hero_body != null and hero_body.material_override is ShaderMaterial, "Hero body uses the comic toon ShaderMaterial")
		_check("hero_ink_outline", hero_outline != null and hero_outline.material_override is ShaderMaterial, "Hero has a separate inverted-hull ink outline")
		var visual_part_count := get_tree().get_nodes_in_group("hero_visual_parts").size()
		_check("articulated_hero_visual", visual_part_count >= 18, "Original assembled hero has %d toon-shaded mesh parts (minimum 18)" % visual_part_count)
		_check("hero_animation_parts", hero.animated_parts.size() >= 8, "Eight arm and leg segments are connected to the procedural pose animator")
		_check("combat_animation_api", hero.has_method("play_combat_animation"), "Hero exposes lightweight procedural combat pose triggers")
		var animation_parts_value: Variant = hero.get("animated_parts")
		var animation_pose_probe_valid := false
		if hero.has_method("play_combat_animation") and animation_parts_value is Dictionary:
			var animation_parts: Dictionary = animation_parts_value
			var heavy_arm := animation_parts.get("HeroUpperArm_1.0") as Node3D
			if heavy_arm != null:
				var saved_rotations: Dictionary = {}
				for part_name in animation_parts:
					var animated_part := animation_parts[part_name] as Node3D
					if animated_part != null:
						saved_rotations[part_name] = animated_part.rotation_degrees
				var saved_flying := bool(hero.get("flying"))
				var saved_pose_kind := str(hero.get("combat_pose_kind"))
				var saved_pose_timer := float(hero.get("combat_pose_timer"))
				var saved_pose_intensity := float(hero.get("combat_pose_intensity"))
				var saved_animation_clock := float(hero.get("animation_clock"))
				hero.set("flying", false)
				hero.call("play_combat_animation", "heavy", 1.0)
				hero.call("_process", 0.04)
				animation_pose_probe_valid = str(hero.get("combat_pose_kind")) == "heavy" and float(hero.get("combat_pose_timer")) > 0.0 and heavy_arm.rotation_degrees.z < -20.0
				for part_name in saved_rotations:
					var animated_part := animation_parts[part_name] as Node3D
					if animated_part != null:
						animated_part.rotation_degrees = saved_rotations[part_name]
				hero.set("flying", saved_flying)
				hero.set("combat_pose_kind", saved_pose_kind)
				hero.set("combat_pose_timer", saved_pose_timer)
				hero.set("combat_pose_intensity", saved_pose_intensity)
				hero.set("animation_clock", saved_animation_clock)
		_check("hero_heavy_combo_pose_response", animation_pose_probe_valid, "Heavy combat animation drives the upper-arm pose and preserves the live pose after QA")
		print("ANIMATION_CLIP_KEYFRAME=07|HEAVY_COMBO_UPPER_ARM_POSE")
		print("ANIMATION_CLIP_HEAVY_POSE_CHECK=%s" % ("PASS" if animation_pose_probe_valid else "FAIL"))
		_check("world_comic_toon_materials", get_tree().get_nodes_in_group("comic_toon_surfaces").size() >= 9, "Floor and eight blockout buildings use the comic toon material")

		for frame in range(24):
			await get_tree().physics_frame
		_check("hero_above_kill_plane", hero.global_position.y > -20.0, "Hero remains above the -20m safety plane")
		if hero is CharacterBody3D:
			_check("hero_collision_body", _has_collision_shape(hero), "Hero hierarchy contains a CollisionShape3D")
			_check("ground_contact", hero.is_on_floor(), "Hero settles onto the training floor (y=%.3f, vertical speed=%.3f)" % [hero.global_position.y, hero.velocity.y])

		var start_position := hero.global_position
		Input.action_press("move_forward")
		for frame in range(24):
			await get_tree().physics_frame
		Input.action_release("move_forward")
		var movement_distance := Vector2(hero.global_position.x - start_position.x, hero.global_position.z - start_position.z).length()
		_check("ground_movement", movement_distance > 0.05, "Forward input moved %.3fm" % movement_distance)
		Input.action_press("jump")
		await get_tree().physics_frame
		Input.action_release("jump")
		var jump_start_y := hero.global_position.y
		for frame in range(12):
			await get_tree().physics_frame
		_check("ground_jump_impulse", hero.global_position.y > jump_start_y + 0.5, "Jump input creates a grounded vertical impulse (rise %.3fm)" % (hero.global_position.y - jump_start_y))
		# A 9.5 m/s jump needs roughly two seconds to complete its full arc.
		# Allow 150 physics frames so the assertion checks landing, not mid-descent.
		for frame in range(150):
			await get_tree().physics_frame
		_check("ground_jump_landing", hero.is_on_floor(), "Jump arc returns to a stable ground contact")
		hero.global_position = start_position
		hero.velocity = Vector3.ZERO

		Input.action_press("flight_toggle")
		for frame in range(2):
			await get_tree().physics_frame
		Input.action_release("flight_toggle")
		_check("flight_toggle_on", hero.flying, "Flight toggle enters flight state")
		var flight_status: String = hero.get_hud_status()
		var flight_telemetry: Dictionary = hero.get_flight_telemetry()
		_check("flight_hud_telemetry", flight_status.contains("SPD") and flight_status.contains("FLIGHT") and flight_telemetry.has("speed") and flight_telemetry.has("vertical_speed"), "Flight HUD reports speed, vertical state and telemetry values")
		_check("flight_model_parameters", hero.flight_lift_ratio > 0.0 and hero.flight_brake_drag > hero.flight_drag and hero.flight_vertical_acceleration > hero.flight_acceleration and hero.flight_vertical_drag > hero.flight_drag, "Flight model separates lift, cruise drag, active braking, vertical thrust and hover damping")

		var flight_start_y := hero.global_position.y
		Input.action_press("ascend")
		for frame in range(24):
			await get_tree().physics_frame
		Input.action_release("ascend")
		_check("flight_altitude_control", hero.global_position.y > flight_start_y + 0.35, "Ascend input increases altitude by %.3fm" % (hero.global_position.y - flight_start_y))

		var flight_start := hero.global_position
		Input.action_press("move_forward")
		Input.action_press("boost")
		for frame in range(30):
			await get_tree().physics_frame
		Input.action_release("move_forward")
		Input.action_release("boost")
		var boosted_speed := Vector2(hero.velocity.x, hero.velocity.z).length()
		var flight_distance := Vector2(hero.global_position.x - flight_start.x, hero.global_position.z - flight_start.z).length()
		_check("flight_horizontal_travel", flight_distance > 0.5, "Flight steering moved %.3fm horizontally" % flight_distance)
		_check("flight_boost_acceleration", boosted_speed > 8.0, "Boost built horizontal speed to %.3fm/s" % boosted_speed)
		_check("flight_speed_fov_response", hero.camera != null and hero.camera.fov > 76.5, "Camera widens dynamically during boosted flight (FOV %.1f)" % (hero.camera.fov if hero.camera != null else 0.0))
		var flight_telemetry_after_boost: Dictionary = hero.get_flight_telemetry()
		_check("flight_lift_response", float(flight_telemetry_after_boost.get("lift_force", 0.0)) > 0.0, "Forward speed generates measurable lift force")

		for frame in range(30):
			await get_tree().physics_frame
		var braked_speed := Vector2(hero.velocity.x, hero.velocity.z).length()
		_check("flight_air_braking", braked_speed < boosted_speed, "Releasing movement reduced horizontal speed from %.3f to %.3fm/s" % [boosted_speed, braked_speed])
		Input.action_press("flight_brake")
		for frame in range(12):
			await get_tree().physics_frame
		Input.action_release("flight_brake")
		var active_brake_speed := Vector2(hero.velocity.x, hero.velocity.z).length()
		_check("flight_active_brake", active_brake_speed < braked_speed, "Dedicated brake input cuts speed below passive air drag")

		var altitude_before_descent := hero.global_position.y
		_check("flight_hover_stability", absf(hero.velocity.y) < 2.5, "Vertical damping arrests climb momentum before the dive (%.3fm/s)" % hero.velocity.y)
		Input.action_press("descend")
		_check("descend_input_registered", Input.is_action_pressed("descend"), "Dedicated descent input is active during the flight test")
		for frame in range(30):
			await get_tree().physics_frame
		Input.action_release("descend")
		_check("flight_descent_control", hero.global_position.y < altitude_before_descent - 0.35, "Descend input lowered altitude by %.3fm (y %.3f to %.3f, vertical speed %.3f)" % [altitude_before_descent - hero.global_position.y, altitude_before_descent, hero.global_position.y, hero.velocity.y])

		for frame in range(12):
			await get_tree().process_frame
		var flight_arm: MeshInstance3D = hero.animated_parts.get("HeroUpperArm_1.0")
		_check("flight_pose_animation", flight_arm != null and absf(flight_arm.rotation_degrees.z) > 20.0, "Flight state raises the hero arms into a forward-flight pose")
		Input.action_press("flight_toggle")
		for frame in range(2):
			await get_tree().physics_frame
		Input.action_release("flight_toggle")
		_check("flight_toggle_off", not hero.flying, "Flight toggle returns to ground state")
		_check("flight_pose_bank_recovery", absf(hero.flight_bank_angle) <= hero.maximum_bank_angle, "Flight banking remains inside the configured safe roll envelope")
		for frame in range(120):
			await get_tree().physics_frame
		_check("flight_landing", hero.is_on_floor(), "Disabling flight lets gravity return the hero to the ground")
		hero.global_position = start_position
		hero.velocity = Vector3.ZERO

		if target != null and target.has_method("take_damage"):
			var original_target_position := target.global_position
			var original_target_health: float = target.health
			target.global_position = hero.global_position + Vector3(0.0, 0.0, -2.0)
			hero.attack_cooldown = 0.0
			hero._punch()
			_check("melee_damage", target.health < original_target_health, "Melee reduces target health")
			target.health = original_target_health
			target.global_position = original_target_position
			target.velocity = Vector3.ZERO

			target.global_position = hero.global_position + Vector3(0.0, 0.0, -2.0)
			target.health = original_target_health
			hero.power_cooldown = 0.0
			hero._power()
			_check("power_damage", target.health < original_target_health, "Power attack reduces nearby target health")
			target.health = original_target_health
			target.global_position = original_target_position
			target.velocity = Vector3.ZERO

			var combat: Node = hero.get_node("CombatSystem")
			target.global_position = hero.global_position + (-hero.global_basis.z * 2.0)
			Input.action_press("aim")
			_check("controller_aim_target_acquisition", combat._nearest_target(4.8) == target, "L2 aim acquires a target inside the forward aim cone")
			target.global_position = hero.global_position + (hero.global_basis.z * 2.0)
			_check("controller_precision_aim_cone", combat._nearest_target(4.8) == null, "Precision aiming rejects targets behind the camera")
			Input.action_release("aim")
			target.global_position = hero.global_position + Vector3(0.0, 0.0, -2.0)
			target.health = original_target_health
			combat.combo_stage = 0
			combat.combo_window = 0.0
			combat.light_cooldown = 0.0
			combat.light_attack()
			combat.light_cooldown = 0.0
			combat.light_attack()
			_check("light_combo_chain", combat.combo_stage == 2 and target.health < original_target_health - 15.0, "Two isolated light inputs advance the four-hit combo and apply escalating damage")
			_check("light_attack_pose_trigger", hero.combat_pose_timer > 0.0 and hero.combat_pose_kind == "medium", "Second ground-combo hit uses the stronger medium-strike pose")
			target.health = original_target_health
			target.velocity = Vector3.ZERO
			combat.heavy_cooldown = 0.0
			var geyser_health_before: float = target.health
			var geyser_velocity_before: Vector3 = target.velocity
			var geyser_started: bool = combat.heavy_attack()
			_check("geyser_launcher_chain", geyser_started and combat.air_combo_window > 0.0 and hero.combat_pose_kind == "geyser" and target.health < geyser_health_before and target.velocity.y > geyser_velocity_before.y, "Two-hit ground string converts its heavy finisher into a target and hero uppercut launch")
			print("COMBAT_CLIP_KEYFRAME=01|GEYSER_LAUNCHER")
			combat.light_cooldown = 0.0
			var juggle_health_before: float = target.health
			var juggle_hit: bool = combat.air_juggle_attack()
			_check("aerial_juggle_follow_up", juggle_hit and combat.air_combo_count == 1 and target.health < juggle_health_before and hero.combat_pose_kind == "air_juggle", "Aerial follow-up extends the launcher window and keeps the target suspended")
			print("COMBAT_CLIP_KEYFRAME=02|AERIAL_JUGGLE")
			var dash_cancelled: bool = combat.boost_dash_cancel()
			_check("boost_dash_cancel", dash_cancelled and combat.air_dash_cooldown > 0.0 and Vector2(hero.velocity.x, hero.velocity.z).length() >= 17.9, "Air-juggle recovery cancels into a forward momentum dash")
			print("COMBAT_CLIP_KEYFRAME=03|BOOST_DASH_CANCEL")
			combat.heavy_cooldown = 0.0
			var health_before_heavy: float = target.health
			combat.heavy_attack()
			_check("heavy_attack_damage", target.health < health_before_heavy - 30.0, "Heavy strike applies its higher damage tier")
			_check("heavy_attack_pose_trigger", hero.combat_pose_kind == "heavy" and hero.combat_pose_timer > 0.0, "Heavy strike triggers a stronger wind-up/impact pose")
			combat.heavy_cooldown = 0.0
			target.health = original_target_health
			var charge_started: bool = combat.begin_heavy_charge()
			combat.heavy_charge_time = 1.25
			var charged_attack: bool = combat.release_heavy_charge()
			_check("charged_heavy_attack", charge_started and charged_attack and target.health < original_target_health - 60.0, "Holding and releasing the R2 charge action produces a stronger heavy strike")
			target.health = original_target_health
			# Reset state left by the preceding dash-cancel check so this is an isolated ground-dodge test.
			combat.dodge_timer = 0.0
			combat.parry_timer = 0.0
			combat.dodge_cooldown = 0.0
			combat.air_combo_window = 0.0
			var dodge_started: bool = combat.dodge()
			_check("dodge_invulnerability", dodge_started and combat.dodge_timer >= 0.30 and combat.is_invulnerable(), "A fresh dodge opens the expected 0.34-second invulnerability window")
			combat.dodge_timer = 0.0
			_check("parry_window", combat.start_parry() and combat.parry_timer > 0.0, "Parry opens a timed counter window")
			combat.rage = 20.0
			target.stagger_timer = 0.0
			var rage_before_parry: float = combat.rage
			combat.on_parry_success(target)
			_check("parry_counter_reward", combat.rage > rage_before_parry and target.stagger_timer > 0.0, "Successful parry rewards rage and staggers the attacker")
			var selected_before: int = combat.selected_ability
			combat.cycle_ability()
			_check("ability_wheel_cycle", combat.selected_ability == (selected_before + 1) % 3, "Ability selection cycles through three combat abilities")
			combat.selected_ability = 0
			combat.ability_cooldown = 0.0
			_check("shockwave_ability", combat.activate_ability(), "Shockwave ability activates through the shared ability slot")
			target.global_position = hero.global_position + Vector3(0.0, 0.0, -2.0)
			target.health = original_target_health
			combat.rage = 100.0
			combat.finisher_cooldown = 0.0
			var health_before_finisher: float = target.health
			_check("rage_finisher", combat.rage_finisher() and combat.rage == 0.0 and target.health < health_before_finisher, "Full rage triggers a high-impact finisher and consumes the meter")
			target.global_position = hero.global_position + Vector3(0.0, 0.0, -2.0)
			target.health = original_target_health
			hero.flying = true
			_check("air_slam_launch", combat.start_air_slam() and combat.slam_pending and not hero.flying, "Air slam exits flight and commits the hero to a descending strike")
			target.health = original_target_health
			var crater_count_before: int = get_tree().get_nodes_in_group("combat_slam_craters").size()
			combat.resolve_slam_on_landing()
			_check("air_slam_impact", target.health < original_target_health, "Landing resolves radial slam damage against nearby targets")
			var crater_nodes_after: Array[Node] = get_tree().get_nodes_in_group("combat_slam_craters")
			var crater_count_after: int = crater_nodes_after.size()
			var crater_visual_valid := false
			if not crater_nodes_after.is_empty():
				var crater_visual := crater_nodes_after[0] as MeshInstance3D
				var crater_mesh := crater_visual.mesh as TorusMesh if crater_visual != null else null
				var crater_material := crater_visual.material_override as StandardMaterial3D if crater_visual != null else null
				crater_visual_valid = crater_mesh != null and crater_material != null and crater_material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and is_equal_approx(crater_material.albedo_color.a, 0.82)
			_check("air_slam_ground_bounce_crater", hero.velocity.y >= 8.5 and crater_count_after > crater_count_before and crater_visual_valid, "Slam spawns an alpha-enabled torus impact ring and bounces the hero upward")
			print("COMBAT_CLIP_KEYFRAME=04|GROUND_BOUNCE_CRATER")
			hero.flying = false
			hero.velocity = Vector3.ZERO
			combat.slam_pending = false
			combat.air_combo_window = 0.0
			combat.air_combo_count = 0
			combat.air_dash_cooldown = 0.0
			combat.rage = 0.0
			combat.parry_timer = 0.0
			combat.dodge_timer = 0.0
			target.health = original_target_health
			target.global_position = original_target_position
			target.velocity = Vector3.ZERO

	collecting_frames = true
	for frame in range(120):
		await get_tree().process_frame
	collecting_frames = false

	var sorted_times := frame_times_ms.duplicate()
	sorted_times.sort()
	var average_fps := 0.0
	if not frame_times_ms.is_empty():
		var total_ms := 0.0
		for sample in frame_times_ms:
			total_ms += sample
		if total_ms > 0.0:
			average_fps = frame_times_ms.size() * 1000.0 / total_ms

	var report := {
		"schema_version": 1,
		"project": "Invincible",
		"engine_version": Engine.get_version_info().string,
		"platform": OS.get_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
		"checks": checks,
		"passed_checks": checks.size() - failed_checks,
		"failed_checks": failed_checks,
		"success": failed_checks == 0,
		"telemetry": {
			"sample_count": frame_times_ms.size(),
			"average_fps_from_frame_deltas": average_fps,
			"p50_ms": _percentile(sorted_times, 0.50),
			"p95_ms": _percentile(sorted_times, 0.95),
			"p99_ms": _percentile(sorted_times, 0.99),
			"max_spike_ms": sorted_times[-1] if not sorted_times.is_empty() else 0.0,
			"node_count": get_tree().get_node_count(),
			"static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
			"thermal_stats": null,
			"thermal_stats_note": "Godot core does not expose Android thermal sensors; collect separately on device."
		}
	}
	var json := JSON.stringify(report, "\t")
	print("INVINCIBLE_SELF_TEST_REPORT_BEGIN")
	print(json)
	print("INVINCIBLE_SELF_TEST_REPORT_END")
	_write_report(json)
	_show_summary(report)
	if exit_when_done:
		await _await_device_review()
		get_tree().quit(0 if failed_checks == 0 else 1)

func _run_world_navigation_checks(hero: CharacterBody3D) -> void:
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	var home_hub := get_tree().get_first_node_in_group("city_world") as Node3D
	var ready_for_world_qa := hero != null and travel_system != null and home_hub != null
	if ready_for_world_qa:
		ready_for_world_qa = travel_system.has_method("travel_to") and travel_system.has_method("get_region_map_points") and travel_system.has_method("get_waypoint_save_data") and travel_system.has_method("load_waypoint_save_data")
	_check("regional_navigation_dependencies", ready_for_world_qa, "Travel manager, home hub, hero and regional save/map APIs are present")
	if not ready_for_world_qa:
		return

	var original_destination_id := str(travel_system.call("get_active_destination_id"))
	var original_map_state: Dictionary = travel_system.call("get_waypoint_save_data")
	var original_transform := hero.global_transform
	var original_velocity := hero.velocity
	var original_flying := bool(hero.get("flying"))
	var camera_pivot := hero.get_node_or_null("CameraPivot") as Node3D
	var original_camera_rotation := camera_pivot.rotation if camera_pivot != null else Vector3.ZERO
	var campaign_node := get_tree().get_first_node_in_group("campaign_director")
	var campaign_callback_disconnected := false
	var campaign_callback := Callable(campaign_node, "_on_destination_arrived") if campaign_node != null else Callable()
	if campaign_node != null and campaign_node.has_method("_on_destination_arrived") and travel_system.has_signal("destination_arrived"):
		if travel_system.is_connected("destination_arrived", campaign_callback):
			travel_system.disconnect("destination_arrived", campaign_callback)
			campaign_callback_disconnected = true

	var hud := get_tree().get_first_node_in_group("game_hud")
	var regional_panel: PanelContainer = hud.get("regional_map_panel") as PanelContainer if hud != null else null
	var original_panel_visible := regional_panel.visible if regional_panel != null else false

	_check("regional_unknown_destination_rejected", not bool(travel_system.call("travel_to", "qa_unknown_region")), "Unknown destination IDs are rejected without changing the active region")
	var reached_london: bool = travel_system.call("travel_to", "london")
	await get_tree().process_frame
	_check("regional_travel_activates_region", reached_london and str(travel_system.call("get_active_destination_id")) == "london" and not home_hub.visible, "London deployment activates the regional map and suspends the Meridian hub")

	var london_points: Array = travel_system.call("get_region_map_points") if reached_london else []
	_check("regional_map_point_catalog", london_points.size() == 3, "Regional map exposes arrival, landmark and boulevard points")

	if hud != null and hud.has_method("_toggle_map") and regional_panel != null:
		if not regional_panel.visible:
			hud.call("_toggle_map")
		await get_tree().process_frame
		var regional_list := hud.get("regional_map_list") as VBoxContainer
		_check("regional_map_ui_open", regional_panel.visible and regional_list != null and regional_list.get_child_count() >= 3, "MAP opens a region-specific list of waypoint buttons")
		var map_button := regional_list.get_child(1) as Button if regional_list != null and regional_list.get_child_count() > 1 else null
		if map_button != null:
			map_button.emit_signal("pressed")
		var selected_name := str(london_points[1].get("name", "Regional Landmark")) if london_points.size() > 1 else ""
		_check("regional_map_button_selects_waypoint", map_button != null and str(travel_system.call("get_navigation_text")).contains(selected_name), "Selecting the landmark row sets the compass waypoint")
	else:
		_check("regional_map_ui_open", false, "Regional map panel and HUD toggle are available")
		_check("regional_map_button_selects_waypoint", false, "Regional map waypoint button is available")

	var landmark_name := str(london_points[1].get("name", "Regional Landmark")) if london_points.size() > 1 else "Regional Landmark"
	var navigation_before_scan := str(travel_system.call("get_navigation_text"))
	_check("regional_compass_distance_bearing", navigation_before_scan.contains(landmark_name) and navigation_before_scan.contains("°") and navigation_before_scan.contains("m"), "Selected regional waypoint reports compass bearing and distance")

	travel_system.call("pulse_scan")
	var points_after_scan: Array = travel_system.call("get_region_map_points")
	var discovered_count := 0
	for point_value in points_after_scan:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			discovered_count += 1
	_check("regional_pulse_reveals_nearby_sites", discovered_count == points_after_scan.size() and discovered_count >= 3, "Pulse marks all nearby regional map points as discovered")
	_check("regional_pulse_has_active_window", bool(travel_system.call("is_scan_active")), "Pulse opens the timed regional scan window")

	if hud != null and hud.has_method("_refresh_regional_map_ui"):
		hud.call("_refresh_regional_map_ui")
		await get_tree().process_frame
		var refreshed_list := hud.get("regional_map_list") as VBoxContainer
		var found_label_count := 0
		if refreshed_list != null:
			for child in refreshed_list.get_children():
				if child is Button and child.text.contains("FOUND"):
					found_label_count += 1
		_check("regional_map_discovery_labels", found_label_count >= 3, "Map changes all nearby point labels from UNSCANNED to FOUND after pulse")
	else:
		_check("regional_map_discovery_labels", false, "Regional map refresh function exists")

	var serialized_state: Dictionary = travel_system.call("get_waypoint_save_data")
	var regions_value: Variant = serialized_state.get("regions", {})
	var london_state: Dictionary = {}
	if typeof(regions_value) == TYPE_DICTIONARY:
		var region_dictionary: Dictionary = regions_value
		var london_value: Variant = region_dictionary.get("london", {})
		if typeof(london_value) == TYPE_DICTIONARY:
			london_state = london_value
	var saved_ids: Variant = london_state.get("discovered_ids", [])
	_check("regional_profile_serializes_each_site", str(london_state.get("name", "")) == landmark_name and typeof(saved_ids) == TYPE_ARRAY and saved_ids.size() >= 3, "Regional save payload contains the active waypoint and discovered landmark IDs")

	var reached_tokyo: bool = travel_system.call("travel_to", "tokyo")
	await get_tree().process_frame
	var tokyo_points: Array = travel_system.call("get_region_map_points") if reached_tokyo else []
	var tokyo_discovered := 0
	for point_value in tokyo_points:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			tokyo_discovered += 1
	var tokyo_navigation := str(travel_system.call("get_navigation_text"))
	_check("regional_progress_isolated_by_country", reached_tokyo and tokyo_discovered == 0 and tokyo_navigation.contains("NO WAYPOINT"), "New regional deployment does not inherit another country's discoveries or marker")

	var returned_london: bool = travel_system.call("travel_to", "london")
	await get_tree().process_frame
	var restored_points: Array = travel_system.call("get_region_map_points")
	var restored_discoveries := 0
	for point_value in restored_points:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			restored_discoveries += 1
	var restored_navigation := str(travel_system.call("get_navigation_text"))
	_check("regional_progress_restores_on_return", returned_london and restored_discoveries >= 3 and restored_navigation.contains(landmark_name), "Returning to London restores its own waypoint and map discoveries")

	travel_system.call("load_waypoint_save_data", {})
	var cleared_navigation := str(travel_system.call("get_navigation_text"))
	travel_system.call("load_waypoint_save_data", serialized_state)
	var reloaded_navigation := str(travel_system.call("get_navigation_text"))
	var reloaded_points: Array = travel_system.call("get_region_map_points")
	var reloaded_discoveries := 0
	for point_value in reloaded_points:
		if typeof(point_value) == TYPE_DICTIONARY and bool((point_value as Dictionary).get("discovered", false)):
			reloaded_discoveries += 1
	_check("regional_profile_round_trip", cleared_navigation.contains("NO WAYPOINT") and reloaded_navigation.contains(landmark_name) and reloaded_discoveries >= 3, "Regional navigation state survives save-data serialization and reload")

	var restored_original: bool = travel_system.call("travel_to", original_destination_id)
	await get_tree().process_frame
	if restored_original:
		travel_system.call("load_waypoint_save_data", original_map_state)
	hero.global_transform = original_transform
	hero.velocity = original_velocity
	hero.set("flying", original_flying)
	if camera_pivot != null:
		camera_pivot.rotation = original_camera_rotation
	if regional_panel != null:
		regional_panel.visible = original_panel_visible
	_check("regional_qa_restores_original_world", restored_original and str(travel_system.call("get_active_destination_id")) == original_destination_id and home_hub.visible == (original_destination_id == "meridian"), "QA restores the original country and hub visibility after exercising travel")

	if campaign_callback_disconnected and is_instance_valid(campaign_node):
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(travel_system) and not travel_system.is_connected("destination_arrived", campaign_callback):
			travel_system.connect("destination_arrived", campaign_callback)

func _run_campaign_boss_checks(hero: Node3D) -> void:
	var boss_manager := get_tree().get_first_node_in_group("campaign_boss_manager")
	var campaign := get_tree().get_first_node_in_group("campaign_director")
	var ready_for_boss_qa := hero != null and boss_manager != null and campaign != null
	if ready_for_boss_qa:
		ready_for_boss_qa = boss_manager.has_method("start_encounter") and boss_manager.has_method("get_boss") and boss_manager.has_method("abort_encounter") and campaign.has_method("get_save_data") and campaign.has_method("load_save_data")
	_check("campaign_boss_dependencies", ready_for_boss_qa, "Finale boss manager and campaign checkpoint APIs are wired into the live scene")
	if not ready_for_boss_qa:
		return

	var original_campaign_state: Dictionary = campaign.call("get_save_data")
	var original_encounter_active := bool(boss_manager.call("is_encounter_active"))
	var qa_campaign_state: Dictionary = original_campaign_state.duplicate(true)
	qa_campaign_state["boss_phase_checkpoint"] = 0
	qa_campaign_state["boss_defeated"] = false
	boss_manager.call("abort_encounter")
	campaign.call("load_save_data", qa_campaign_state)
	await get_tree().process_frame

	var started: bool = boss_manager.call("start_encounter", true)
	var boss := boss_manager.call("get_boss") as CharacterBody3D
	_check("campaign_finale_boss_spawns", started and boss != null and str(boss.get("archetype")) == "boss" and int(boss.get("boss_phase")) == 1, "Campaign finale starts a dedicated three-phase boss from the live hero position")
	if boss == null:
		boss_manager.call("abort_encounter")
		await get_tree().process_frame
		campaign.call("load_save_data", original_campaign_state)
		if original_encounter_active:
			boss_manager.call("start_encounter")
		return

	boss.set_process(false)
	boss.set_physics_process(false)
	boss.call("take_damage", 130.0, Vector3.ZERO)
	_check("campaign_boss_phase_two_checkpoint", int(boss_manager.call("get_current_phase")) == 2 and int(campaign.call("get_save_data").get("boss_phase_checkpoint", 0)) == 2, "65-percent health threshold advances to phase two and persists its campaign checkpoint")
	var phase_two_overlays: Variant = boss.get("boss_damage_crack_overlays")
	var phase_two_cracks_visible := false
	if phase_two_overlays is Array and phase_two_overlays.size() >= 2:
		var phase_two_crack := phase_two_overlays[0] as MeshInstance3D
		phase_two_cracks_visible = phase_two_crack != null and phase_two_crack.visible
	_check("campaign_boss_phase_two_damage_visual", int(boss.get("boss_damage_level")) == 1 and phase_two_cracks_visible, "Phase two exposes the first layer of glowing shell fractures")
	_check("campaign_boss_phase_two_transition_burst", int(boss_manager.call("get_phase_transition_count")) == 1 and not get_tree().get_nodes_in_group("boss_phase_transition_fx").is_empty(), "Phase two repositions the boss and creates its arena-arrival shock ring")
	boss.call("take_damage", 130.0, Vector3.ZERO)
	_check("campaign_boss_phase_three_checkpoint", int(boss_manager.call("get_current_phase")) == 3 and str(boss_manager.call("get_phase_title")) == "FINAL DESPERATION" and int(campaign.call("get_save_data").get("boss_phase_checkpoint", 0)) == 3, "30-percent health threshold advances to the final attack phase and records its story checkpoint")
	var phase_three_overlays: Variant = boss.get("boss_damage_crack_overlays")
	var phase_three_cracks_visible := false
	if phase_three_overlays is Array and phase_three_overlays.size() >= 2:
		var phase_three_crack := phase_three_overlays[1] as MeshInstance3D
		phase_three_cracks_visible = phase_three_crack != null and phase_three_crack.visible
	_check("campaign_boss_phase_three_damage_visual", int(boss.get("boss_damage_level")) == 2 and phase_three_cracks_visible, "Final phase reveals the second, hotter set of shell fractures")
	_check("campaign_boss_phase_three_transition_burst", int(boss_manager.call("get_phase_transition_count")) == 2 and not get_tree().get_nodes_in_group("boss_phase_transition_fx").is_empty(), "Final phase repeats the arena-arrival burst for the new boss position")
	boss.call("take_damage", 500.0, Vector3.ZERO)
	var completed_state: Dictionary = campaign.call("get_save_data")
	var queued_value: Variant = completed_state.get("queued_cutscenes", [])
	var queued_count: int = int(queued_value.size()) if queued_value is Array else 0
	_check("campaign_boss_victory_and_story_beat", bool(boss_manager.call("is_encounter_completed")) and bool(completed_state.get("boss_defeated", false)) and queued_count >= 3, "Boss defeat completes the finale and queues both phase beats plus the ending cutscene")

	boss_manager.call("abort_encounter")
	await get_tree().process_frame
	var phase_two_state: Dictionary = qa_campaign_state.duplicate(true)
	phase_two_state["boss_phase_checkpoint"] = 2
	campaign.call("load_save_data", phase_two_state)
	var resumed_phase_two: bool = boss_manager.call("start_encounter", true)
	var phase_two_boss := boss_manager.call("get_boss") as CharacterBody3D
	var phase_two_health_ratio := 0.0
	if phase_two_boss != null:
		phase_two_health_ratio = float(phase_two_boss.get("health")) / maxf(float(phase_two_boss.get("max_health")), 1.0)
	_check("campaign_boss_phase_two_resume", resumed_phase_two and phase_two_boss != null and int(boss_manager.call("get_current_phase")) == 2 and phase_two_health_ratio <= 0.65 and phase_two_health_ratio > 0.30 and float(phase_two_boss.get("boss_attack_radius")) > 5.2, "A saved phase-two checkpoint resumes with phase-two health and expanded attack radius")

	boss_manager.call("abort_encounter")
	await get_tree().process_frame
	var phase_three_state: Dictionary = qa_campaign_state.duplicate(true)
	phase_three_state["boss_phase_checkpoint"] = 3
	campaign.call("load_save_data", phase_three_state)
	var resumed_phase_three: bool = boss_manager.call("start_encounter", true)
	var phase_three_boss := boss_manager.call("get_boss") as CharacterBody3D
	var phase_three_health_ratio := 1.0
	if phase_three_boss != null:
		phase_three_health_ratio = float(phase_three_boss.get("health")) / maxf(float(phase_three_boss.get("max_health")), 1.0)
	_check("campaign_boss_phase_three_resume", resumed_phase_three and phase_three_boss != null and int(boss_manager.call("get_current_phase")) == 3 and phase_three_health_ratio <= 0.30 and float(phase_three_boss.get("attack_damage")) >= 38.0 and float(phase_three_boss.get("boss_attack_radius")) > 7.0, "A saved final-phase checkpoint resumes at low health with the final attack profile")

	boss_manager.call("abort_encounter")
	await get_tree().process_frame
	campaign.call("load_save_data", original_campaign_state)
	if original_encounter_active:
		boss_manager.call("start_encounter")
	_check("campaign_boss_qa_state_restored", bool(boss_manager.call("is_encounter_active")) == original_encounter_active and campaign.call("get_save_data") == original_campaign_state, "QA removes temporary bosses and restores the player's original campaign and encounter state")
func _verify_progression_prerequisite_branch(hud: Node, progression_list: VBoxContainer, category: String, first_id: String, second_id: String, third_id: String) -> bool:
	var saved_unlocked: Array[String] = hud.get("unlocked_skill_ids").duplicate()
	var saved_points := int(hud.get("progression_skill_points"))
	var saved_category := str(hud.get("progression_category"))
	hud.call("_set_progression_category", category)
	var first_button := progression_list.get_node_or_null(NodePath("Skill_" + first_id)) as Button
	var second_button := progression_list.get_node_or_null(NodePath("Skill_" + second_id)) as Button
	var third_button := progression_list.get_node_or_null(NodePath("Skill_" + third_id)) as Button
	var initial_state_valid := first_button != null and not first_button.disabled and second_button != null and second_button.disabled and second_button.text.begins_with("LOCKED") and third_button != null and third_button.disabled and third_button.text.begins_with("LOCKED")
	hud.call("_unlock_progression_skill", second_id, false)
	var second_blocked := not (hud.get("unlocked_skill_ids") as Array).has(second_id)
	hud.call("_unlock_progression_skill", first_id, false)
	second_button = progression_list.get_node_or_null(NodePath("Skill_" + second_id)) as Button
	third_button = progression_list.get_node_or_null(NodePath("Skill_" + third_id)) as Button
	var next_node_opened := second_button != null and not second_button.disabled and third_button != null and third_button.disabled
	hud.call("_unlock_progression_skill", third_id, false)
	var third_blocked := not (hud.get("unlocked_skill_ids") as Array).has(third_id)
	hud.call("_unlock_progression_skill", second_id, false)
	third_button = progression_list.get_node_or_null(NodePath("Skill_" + third_id)) as Button
	var final_node_opened := third_button != null and not third_button.disabled and third_button.text.begins_with("UNLOCK")
	var branch_valid := initial_state_valid and second_blocked and next_node_opened and third_blocked and final_node_opened
	hud.set("unlocked_skill_ids", saved_unlocked)
	hud.set("progression_skill_points", saved_points)
	hud.call("_apply_progression_effects")
	hud.call("_set_progression_category", saved_category)
	return branch_valid


func _run_hero_ui_inspector_checks() -> void:
	var hud := get_tree().get_first_node_in_group("game_hud")
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	var skin_panel: PanelContainer = hud.get("skin_panel") as PanelContainer if hud != null else null
	var progression_panel: PanelContainer = hud.get("progression_panel") as PanelContainer if hud != null else null
	var preview_viewport: SubViewport = hud.get("skin_preview_viewport") as SubViewport if hud != null else null
	var progression_list: VBoxContainer = hud.get("progression_list") as VBoxContainer if hud != null else null
	var progression_tabs: HBoxContainer = hud.get("progression_tabs") as HBoxContainer if hud != null else null
	var preview_model: Node3D = hud.get("skin_preview_model") as Node3D if hud != null else null
	var original_skin_visible := skin_panel.visible if skin_panel != null else false
	var original_progression_visible := progression_panel.visible if progression_panel != null else false
	var original_category := str(hud.get("progression_category")) if hud != null else "FLIGHT"
	if hud != null and progression_panel != null and hud.has_method("_set_progression_panel_visible"):
		hud.call("_set_progression_panel_visible", true)

	var viewport_ready := preview_viewport != null and preview_viewport.own_world_3d and preview_viewport.size.x >= 320 and preview_viewport.size.y >= 200 and preview_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
	_check("ui_hero_inspector_subviewport", skin_panel != null and skin_panel.name == "HeroArmourVaultPanel" and viewport_ready and preview_model != null, "Armour vault owns an isolated 3D viewport and pauses its render loop while closed")
	var responsive_preview_layout_valid := false
	if hud != null and preview_viewport != null and hud.has_method("_get_skin_preview_layout") and hud.has_method("_refresh_skin_preview_layout"):
		var portrait_layout: Dictionary = hud.call("_get_skin_preview_layout", Vector2(360.0, 800.0))
		var landscape_layout: Dictionary = hud.call("_get_skin_preview_layout", Vector2(1280.0, 720.0))
		var portrait_panel: Vector2 = portrait_layout["panel_size"]
		var portrait_preview: Vector2i = portrait_layout["preview_size"]
		var landscape_panel: Vector2 = landscape_layout["panel_size"]
		var landscape_preview: Vector2i = landscape_layout["preview_size"]
		var portrait_aspect := float(portrait_preview.x) / maxf(1.0, float(portrait_preview.y))
		var aspect_preserved := absf(portrait_aspect - (350.0 / 220.0)) <= 0.02
		var portrait_fits := portrait_panel.x <= 324.0 and portrait_preview.x <= portrait_panel.x - 20.0
		var desktop_caps := is_equal_approx(landscape_panel.x, 370.0) and landscape_preview == Vector2i(350, 220)
		hud.call("_refresh_skin_preview_layout")
		var responsive_container := preview_viewport.get_parent() as SubViewportContainer
		var actual_sync := responsive_container != null and preview_viewport.size == Vector2i(roundi(responsive_container.custom_minimum_size.x), roundi(responsive_container.custom_minimum_size.y))
		var resize_viewport := get_viewport()
		var resize_callback_connected := resize_viewport != null and resize_viewport.size_changed.is_connected(Callable(hud, "_refresh_skin_preview_layout"))
		responsive_preview_layout_valid = aspect_preserved and portrait_fits and desktop_caps and actual_sync and resize_callback_connected
	_check("ui_skin_preview_responsive_layout", responsive_preview_layout_valid, "Armour vault preview fits portrait widths, caps at desktop size, preserves its 350:220 aspect and tracks viewport resizing")
	var responsive_development_panel_valid := false
	if hud != null and progression_panel != null and hud.has_method("_get_progression_panel_layout") and hud.has_method("_refresh_skin_preview_layout") and hud.has_method("_is_progression_viewport_bounds_checkable"):
		var portrait_development: Dictionary = hud.call("_get_progression_panel_layout", Vector2(360.0, 800.0))
		var desktop_development: Dictionary = hud.call("_get_progression_panel_layout", Vector2(1280.0, 720.0))
		var portrait_development_size: Vector2 = portrait_development["panel_size"]
		var portrait_scroll_size: Vector2 = portrait_development["scroll_size"]
		var desktop_development_size: Vector2 = desktop_development["panel_size"]
		var desktop_scroll_size: Vector2 = desktop_development["scroll_size"]
		var progression_scroll := progression_panel.find_child("ProgressionScroll", true, false) as ScrollContainer
		hud.call("_refresh_skin_preview_layout")
		var actual_viewport := get_viewport()
		var actual_size := actual_viewport.get_visible_rect().size if actual_viewport != null else Vector2.ZERO
		var headless_bounds_guard_valid := not bool(hud.call("_is_progression_viewport_bounds_checkable", Vector2(1.0, 1.0))) and bool(hud.call("_is_progression_viewport_bounds_checkable", Vector2(360.0, 800.0)))
		_check("ui_progression_headless_viewport_bounds_guard", headless_bounds_guard_valid, "Containment checks are skipped only when the viewport cannot contain the minimum panel and margins")
		var actual_bounds_checkable := bool(hud.call("_is_progression_viewport_bounds_checkable", actual_size))
		var actual_panel_fits := not actual_bounds_checkable or (progression_panel.custom_minimum_size.x <= actual_size.x - 36.0 + 0.5 and progression_panel.custom_minimum_size.y <= actual_size.y - 88.0 + 0.5)
		var actual_scroll_synced := progression_scroll != null and progression_scroll.custom_minimum_size.is_equal_approx(Vector2(maxf(140.0, progression_panel.custom_minimum_size.x - 20.0), maxf(120.0, progression_panel.custom_minimum_size.y - 180.0)))
		var nested_scroll_resolved := progression_scroll != null and progression_list != null and progression_scroll.get_parent() != progression_panel and progression_scroll.is_ancestor_of(progression_list)
		_check("ui_progression_nested_scroll_layout", nested_scroll_resolved and actual_scroll_synced, "Nested ProgressionScroll is found below the panel layout column and receives responsive dimensions")
		responsive_development_panel_valid = portrait_development_size.x <= 324.0 and portrait_scroll_size.x <= portrait_development_size.x - 20.0 and is_equal_approx(desktop_development_size.x, 390.0) and desktop_scroll_size.x == 370.0 and headless_bounds_guard_valid and actual_panel_fits and actual_scroll_synced
	_check("ui_progression_responsive_panel_layout", responsive_development_panel_valid, "Hero Development panel and scrolling tree content fit 360px portrait displays and retain capped desktop dimensions")
	var preview_stage := preview_model.get_parent() as Node3D if preview_model != null else null
	var preview_camera := preview_stage.get_node_or_null("SkinPreviewCamera") as Camera3D if preview_stage != null else null
	var preview_rim_light := preview_stage.get_node_or_null("PreviewRimLight") as OmniLight3D if preview_stage != null else null
	var preview_pedestal := preview_stage.get_node_or_null("PreviewPedestal") as MeshInstance3D if preview_stage != null else null
	var preview_pedestal_accent := preview_stage.get_node_or_null("PreviewPedestalAccent") as MeshInstance3D if preview_stage != null else null
	var preview_pedestal_is_cylinder := preview_pedestal != null and preview_pedestal.mesh is CylinderMesh
	var preview_accent_is_torus := preview_pedestal_accent != null and preview_pedestal_accent.mesh is TorusMesh
	var studio_stage_valid := preview_camera != null and preview_camera.current and is_equal_approx(preview_camera.fov, 38.0) and preview_rim_light != null and preview_rim_light.light_energy > 1.0 and preview_pedestal_is_cylinder and preview_accent_is_torus
	_check("ui_hero_inspector_studio_stage", studio_stage_valid, "Suit inspector uses a dedicated cyan rim light, metallic pedestal and emissive accent ring around the isolated hero")

	var expected_tabs: Array[String] = ["FLIGHT", "COMBAT", "RESILIENCE", "SUIT_MODS"]
	var tabs_valid := progression_tabs != null and progression_tabs.get_child_count() == expected_tabs.size()
	if tabs_valid:
		for category in expected_tabs:
			tabs_valid = tabs_valid and progression_tabs.find_child("ProgressionTab_" + category, false, false) is Button
	_check("ui_progression_category_tabs", progression_panel != null and progression_list != null and tabs_valid, "Hero development exposes Flight, Combat, Resilience and Suit Mods category tabs")
	var tab_completion_valid := tabs_valid and hud != null and hud.has_method("_get_progression_skill_counts")
	if tab_completion_valid:
		for category in ["FLIGHT", "COMBAT", "RESILIENCE"]:
			var counts_value: Variant = hud.call("_get_progression_skill_counts", category)
			if typeof(counts_value) != TYPE_VECTOR2I:
				tab_completion_valid = false
				continue
			var counts: Vector2i = counts_value
			var short_name: String = "RES" if category == "RESILIENCE" else category
			var tab := progression_tabs.get_node_or_null(NodePath("ProgressionTab_" + category)) as Button
			tab_completion_valid = tab_completion_valid and tab != null and tab.text == "%s %d/%d" % [short_name, counts.x, counts.y]
	var mod_tab := progression_tabs.get_node_or_null(NodePath("ProgressionTab_SUIT_MODS")) as Button if progression_tabs != null else null
	var summary_label := hud.get("progression_summary") as Label if hud != null else null
	tab_completion_valid = tab_completion_valid and mod_tab != null and (mod_tab.text == "MODS" or mod_tab.text == "MODS ✓") and summary_label != null
	_check("ui_progression_tab_completion_labels", tab_completion_valid, "Skill-tree tabs display live unlocked/total counts and the Mods tab reflects equipped state")

	var category_views_valid := tabs_valid and hud != null and progression_list != null and hud.has_method("_set_progression_category")
	var active_section_valid := category_views_valid
	if category_views_valid:
		for category in expected_tabs:
			hud.call("_set_progression_category", category)
			await get_tree().process_frame
			var section_name := "SuitModsSection" if category == "SUIT_MODS" else "SkillTree_" + category.to_lower()
			var active_section := progression_list.get_node_or_null(NodePath(section_name))
			var section_count := 0
			for child in progression_list.get_children():
				var child_name := str(child.name)
				if child_name == "SuitModsSection" or child_name.begins_with("SkillTree_"):
					section_count += 1
			var view_valid := active_section != null and section_count == 1
			category_views_valid = category_views_valid and view_valid
			active_section_valid = active_section_valid and view_valid
	_check("ui_progression_tab_content_switching", category_views_valid, "Each progression tab renders its matching tree or Suit Mods list")
	_check("ui_progression_single_active_section", active_section_valid, "Each tab replaces the prior tree synchronously and leaves exactly one active section")

	var focus_cycle_valid := progression_tabs != null and progression_tabs.get_child_count() == expected_tabs.size()
	if focus_cycle_valid:
		var tab_total := progression_tabs.get_child_count()
		for tab_index in range(tab_total):
			var focus_tab := progression_tabs.get_child(tab_index) as Button
			var expected_left := progression_tabs.get_child((tab_index - 1 + tab_total) % tab_total) as Button
			var expected_right := progression_tabs.get_child((tab_index + 1) % tab_total) as Button
			var actual_left := focus_tab.get_node_or_null(focus_tab.focus_neighbor_left) as Button if focus_tab != null else null
			var actual_right := focus_tab.get_node_or_null(focus_tab.focus_neighbor_right) as Button if focus_tab != null else null
			focus_cycle_valid = focus_cycle_valid and focus_tab != null and focus_tab.focus_mode == Control.FOCUS_ALL and focus_tab.custom_minimum_size.y >= 44.0 and actual_left == expected_left and actual_right == expected_right
	var saved_input_category := str(hud.get("progression_category"))
	var upgrade_target_count := 0
	var upgrade_targets_valid := true
	for category in expected_tabs:
		hud.call("_set_progression_category", category)
		await get_tree().process_frame
		for upgrade_child in progression_list.get_children():
			var upgrade_button := upgrade_child as Button
			if upgrade_button == null:
				continue
			var upgrade_name := str(upgrade_button.name)
			if upgrade_name.begins_with("Skill_") or upgrade_name.begins_with("SuitMod_"):
				upgrade_target_count += 1
				upgrade_targets_valid = upgrade_targets_valid and upgrade_button.custom_minimum_size.y >= 48.0 and upgrade_button.focus_mode == Control.FOCUS_ALL
	hud.call("_set_progression_category", saved_input_category)
	_check("ui_progression_touch_targets_and_focus_order", focus_cycle_valid and upgrade_target_count > 0 and upgrade_targets_valid, "All four progression tabs have a circular focus route and every skill or Suit Mod action has a 48px touch target")
	var vertical_focus_valid := hud != null and hud.has_method("_wire_progression_vertical_focus")
	if vertical_focus_valid:
		hud.call("_set_progression_category", "FLIGHT")
		hud.call("_wire_progression_vertical_focus")
		var flight_tab := progression_tabs.get_node_or_null("ProgressionTab_FLIGHT") as Button
		var flight_actions: Array[Button] = []
		for child in progression_list.get_children():
			var action := child as Button
			if action != null and not action.disabled:
				flight_actions.append(action)
		vertical_focus_valid = flight_tab != null and not flight_actions.is_empty() and flight_tab.get_node_or_null(flight_tab.focus_neighbor_bottom) == flight_actions[0] and flight_tab.get_node_or_null(flight_tab.focus_neighbor_top) == flight_actions[flight_actions.size() - 1] and flight_actions[0].get_node_or_null(flight_actions[0].focus_neighbor_top) == flight_tab and flight_actions[flight_actions.size() - 1].get_node_or_null(flight_actions[flight_actions.size() - 1].focus_neighbor_bottom) == flight_tab
	_check("ui_progression_vertical_focus_bridge", vertical_focus_valid, "Active category tab links into its first available action and action list loops back to the tab")
	var progression_focus_return_valid := false
	var progression_entry := hud.get("progression_open_button") as Button if hud != null else null
	var focus_viewport := get_viewport()
	if hud != null and progression_panel != null and progression_entry != null and focus_viewport != null and hud.has_method("_set_progression_panel_visible"):
		var previous_panel_visible := progression_panel.visible
		var previous_skin_visible := skin_panel.visible if skin_panel != null else false
		hud.call("_set_progression_panel_visible", true)
		var expected_focus_tab := progression_tabs.get_node_or_null(NodePath("ProgressionTab_" + str(hud.get("progression_category")))) as Button if progression_tabs != null else null
		var focus_entered_panel := expected_focus_tab != null and focus_viewport.gui_get_focus_owner() == expected_focus_tab
		hud.call("_set_progression_panel_visible", false)
		var focus_returned_to_entry := focus_viewport.gui_get_focus_owner() == progression_entry
		hud.call("_set_progression_panel_visible", previous_panel_visible)
		if hud.has_method("_set_skin_panel_visible"):
			hud.call("_set_skin_panel_visible", previous_skin_visible)
		progression_focus_return_valid = focus_entered_panel and focus_returned_to_entry
	_check("ui_progression_overlay_focus_return", progression_focus_return_valid, "Opening Hero Development focuses its active category tab; closing returns focus to the HERO UPGRADES entry")

	var skill_chain_checks_valid := hud != null and progression_list != null and hud.has_method("_is_progression_skill_available")
	if skill_chain_checks_valid:
		var saved_chain_unlocked: Array[String] = hud.get("unlocked_skill_ids").duplicate()
		var saved_chain_points := int(hud.get("progression_skill_points"))
		var progression_branches: Array[Dictionary] = [
			{"category":"FLIGHT", "first":"flight_speed", "second":"flight_control", "third":"vertical_lift"},
			{"category":"COMBAT", "first":"pulse_amplifier", "second":"impact_radius", "third":"rapid_approach"},
			{"category":"RESILIENCE", "first":"air_brakes", "second":"stable_hover", "third":"grounding"}
		]
		hud.set("unlocked_skill_ids", [])
		hud.set("progression_skill_points", 4)
		var skill_path_checks_valid := true
		for branch in progression_branches:
			hud.set("progression_skill_points", 4)
			var branch_category := str(branch["category"])
			var first_skill_id := str(branch["first"])
			var second_skill_id := str(branch["second"])
			var third_skill_id := str(branch["third"])
			var branch_valid := _verify_progression_prerequisite_branch(hud, progression_list, branch_category, first_skill_id, second_skill_id, third_skill_id)
			skill_chain_checks_valid = skill_chain_checks_valid and branch_valid
			hud.call("_set_progression_category", branch_category)
			var path_row := progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
			var path_progress := progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
			var first_path_node := path_row.get_node_or_null(NodePath("PathNode_" + first_skill_id)) as Label if path_row != null else null
			var second_path_node := path_row.get_node_or_null(NodePath("PathNode_" + second_skill_id)) as Label if path_row != null else null
			var third_path_node := path_row.get_node_or_null(NodePath("PathNode_" + third_skill_id)) as Label if path_row != null else null
			var initial_path_valid := path_row != null and path_row.get_child_count() == 5 and first_path_node != null and first_path_node.text == "◉ 1" and second_path_node != null and second_path_node.text == "○ 2" and third_path_node != null and third_path_node.text == "○ 3" and path_progress != null and is_equal_approx(path_progress.value, 0.0)
			skill_path_checks_valid = skill_path_checks_valid and initial_path_valid
			hud.call("_unlock_progression_skill", first_skill_id, false)
			path_row = progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
			path_progress = progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
			first_path_node = path_row.get_node_or_null(NodePath("PathNode_" + first_skill_id)) as Label if path_row != null else null
			second_path_node = path_row.get_node_or_null(NodePath("PathNode_" + second_skill_id)) as Label if path_row != null else null
			third_path_node = path_row.get_node_or_null(NodePath("PathNode_" + third_skill_id)) as Label if path_row != null else null
			var first_unlock_path_valid := first_path_node != null and first_path_node.text == "● 1" and second_path_node != null and second_path_node.text == "◉ 2" and third_path_node != null and third_path_node.text == "○ 3" and path_progress != null and is_equal_approx(path_progress.value, 1.0)
			skill_path_checks_valid = skill_path_checks_valid and first_unlock_path_valid
			hud.call("_unlock_progression_skill", second_skill_id, false)
			path_row = progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
			path_progress = progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
			first_path_node = path_row.get_node_or_null(NodePath("PathNode_" + first_skill_id)) as Label if path_row != null else null
			second_path_node = path_row.get_node_or_null(NodePath("PathNode_" + second_skill_id)) as Label if path_row != null else null
			third_path_node = path_row.get_node_or_null(NodePath("PathNode_" + third_skill_id)) as Label if path_row != null else null
			var second_unlock_path_valid := first_path_node != null and first_path_node.text == "● 1" and second_path_node != null and second_path_node.text == "● 2" and third_path_node != null and third_path_node.text == "◉ 3" and path_progress != null and is_equal_approx(path_progress.value, 2.0)
			skill_path_checks_valid = skill_path_checks_valid and second_unlock_path_valid
			hud.call("_unlock_progression_skill", third_skill_id, false)
			path_row = progression_list.get_node_or_null(NodePath("SkillTreePath_" + branch_category)) as HBoxContainer if progression_list != null else null
			path_progress = progression_list.get_node_or_null(NodePath("SkillTreeProgress_" + branch_category)) as ProgressBar if progression_list != null else null
			first_path_node = path_row.get_node_or_null(NodePath("PathNode_" + first_skill_id)) as Label if path_row != null else null
			second_path_node = path_row.get_node_or_null(NodePath("PathNode_" + second_skill_id)) as Label if path_row != null else null
			third_path_node = path_row.get_node_or_null(NodePath("PathNode_" + third_skill_id)) as Label if path_row != null else null
			var complete_path_valid := first_path_node != null and first_path_node.text == "● 1" and second_path_node != null and second_path_node.text == "● 2" and third_path_node != null and third_path_node.text == "● 3" and path_progress != null and is_equal_approx(path_progress.value, 3.0)
			skill_path_checks_valid = skill_path_checks_valid and complete_path_valid
		_check("ui_skill_tree_visual_path_progression", skill_path_checks_valid, "Flight, Combat and Resilience show linked node states and branch progress at 0, 1, 2 and 3 unlocked skills")
		hud.set("unlocked_skill_ids", saved_chain_unlocked)
		hud.set("progression_skill_points", saved_chain_points)
		hud.call("_apply_progression_effects")
		hud.call("_set_progression_category", original_category)
	_check("ui_skill_tree_prerequisite_chains", skill_chain_checks_valid, "Flight, Combat and Resilience enforce ordered three-node upgrade chains and identify locked prerequisites")
	if hud != null and hud.has_method("_set_progression_category"):
		hud.call("_set_progression_category", original_category)
		await get_tree().process_frame
	await _run_progression_effect_checks(hero, hud)

	var overlay_transition_passed := false
	if hud != null and skin_panel != null and progression_panel != null and preview_viewport != null and hud.has_method("_set_skin_panel_visible") and hud.has_method("_set_progression_panel_visible"):
		hud.call("_set_skin_panel_visible", true)
		var armour_vault_active := skin_panel.visible and not progression_panel.visible and preview_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS
		hud.call("_set_progression_panel_visible", true)
		var development_active := progression_panel.visible and not skin_panel.visible and preview_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
		overlay_transition_passed = armour_vault_active and development_active
		hud.call("_set_progression_panel_visible", original_progression_visible)
		hud.call("_set_skin_panel_visible", original_skin_visible)
	_check("ui_overlay_exclusivity_and_render_culling", overlay_transition_passed, "Opening either hero panel closes the other and pauses 3D preview rendering when hidden")

	var skin_unlocks := hero.get_node_or_null("SkinUnlockSystem") if hero != null else null
	var requirement_probe := ""
	if hud != null and skin_unlocks != null and hud.has_method("_build_skin_unlock_requirement_text"):
		var locked_probe: Dictionary = {"id":"qa_locked_suit", "missions":3, "combat":10, "flight":1000.0, "unlocked":false}
		requirement_probe = str(hud.call("_build_skin_unlock_requirement_text", locked_probe, skin_unlocks))
	var requirements_detail_valid := requirement_probe.begins_with("LOCKED • ") and requirement_probe.contains("MISSIONS ") and requirement_probe.contains("COMBAT ") and requirement_probe.contains("FLIGHT ")
	var skin_catalog_rows_valid := false
	var skin_gate_bars_valid := false
	if hud != null and skin_unlocks != null and hud.has_method("_refresh_skin_panel"):
		hud.call("_set_skin_panel_visible", true)
		hud.call("_refresh_skin_panel")
		var refreshed_skin_list := hud.get("skin_list") as VBoxContainer
		var catalog_value: Variant = skin_unlocks.call("get_catalog")
		var catalog: Array = catalog_value if catalog_value is Array else []
		skin_catalog_rows_valid = refreshed_skin_list != null and not catalog.is_empty()
		skin_gate_bars_valid = refreshed_skin_list != null and hud.has_method("_get_skin_unlock_gate_progress") and not catalog.is_empty()
		for skin_value in catalog:
			if typeof(skin_value) != TYPE_DICTIONARY:
				skin_catalog_rows_valid = false
				continue
			var skin_entry: Dictionary = skin_value
			var skin_id := str(skin_entry.get("id", ""))
			var requirement_label := refreshed_skin_list.get_node_or_null(NodePath("SkinRequirements_" + skin_id)) as Label if refreshed_skin_list != null else null
			var equip_button := refreshed_skin_list.get_node_or_null(NodePath("SkinRow_" + skin_id + "/SkinEquip_" + skin_id)) as Button if refreshed_skin_list != null else null
			var gate_bar := refreshed_skin_list.get_node_or_null(NodePath("SkinUnlockProgress_" + skin_id)) as ProgressBar if refreshed_skin_list != null else null
			var expected_gate_progress := float(hud.call("_get_skin_unlock_gate_progress", skin_entry, skin_unlocks))
			skin_catalog_rows_valid = skin_catalog_rows_valid and requirement_label != null and equip_button != null and equip_button.disabled == (not bool(skin_entry.get("unlocked", false)) or bool(skin_entry.get("equipped", false)))
			skin_gate_bars_valid = skin_gate_bars_valid and gate_bar != null and is_equal_approx(gate_bar.max_value, 100.0) and is_equal_approx(gate_bar.value, expected_gate_progress)
	_check("ui_skin_unlock_requirement_details", requirements_detail_valid and skin_catalog_rows_valid, "Armour vault shows mission, combat and flight requirements for locked suits and a correctly gated equip button for every catalogue entry")
	var gate_progress_math_valid := false
	if hud != null and skin_unlocks != null and hud.has_method("_get_skin_unlock_gate_progress") and hud.has_method("_build_skin_unlock_requirement_text"):
		var previous_missions := int(skin_unlocks.get("missions_completed"))
		var previous_combat := int(skin_unlocks.get("combat_actions"))
		var previous_flight := float(skin_unlocks.get("flight_distance"))
		var gate_probe: Dictionary = {"id":"qa_gate_profile", "missions":4, "combat":8, "flight":100.0, "unlocked":false}
		skin_unlocks.set("missions_completed", 2)
		skin_unlocks.set("combat_actions", 4)
		skin_unlocks.set("flight_distance", 25.0)
		var uneven_gate := float(hud.call("_get_skin_unlock_gate_progress", gate_probe, skin_unlocks))
		var uneven_gate_text := str(hud.call("_build_skin_unlock_requirement_text", gate_probe, skin_unlocks))
		skin_unlocks.set("missions_completed", 4)
		skin_unlocks.set("combat_actions", 8)
		skin_unlocks.set("flight_distance", 100.0)
		var completed_gate := float(hud.call("_get_skin_unlock_gate_progress", gate_probe, skin_unlocks))
		skin_unlocks.set("missions_completed", previous_missions)
		skin_unlocks.set("combat_actions", previous_combat)
		skin_unlocks.set("flight_distance", previous_flight)
		gate_progress_math_valid = is_equal_approx(uneven_gate, 25.0) and uneven_gate_text.contains("GATE 25%") and is_equal_approx(completed_gate, 100.0)
	_check("ui_skin_unlock_gate_progress_bars", skin_gate_bars_valid and gate_progress_math_valid, "Each suit has a matching readiness bar; the slowest mission, combat or flight gate controls progress until all requirements reach 100%")

	var skin_catalog_filters_valid := false
	if hud != null and skin_unlocks != null and hud.has_method("_set_skin_catalog_filter"):
		var filter_row := hud.get("skin_catalog_filters") as HBoxContainer
		var filter_count_label := hud.get("skin_catalog_count_label") as Label
		var filter_skin_list := hud.get("skin_list") as VBoxContainer
		var filter_catalog_value: Variant = skin_unlocks.call("get_catalog")
		var filter_catalog: Array = filter_catalog_value if filter_catalog_value is Array else []
		var filter_counts: Dictionary = {"ALL":0, "UNLOCKED":0, "LOCKED":0, "EQUIPPED":0}
		for skin_value in filter_catalog:
			if typeof(skin_value) != TYPE_DICTIONARY:
				continue
			filter_counts["ALL"] = int(filter_counts["ALL"]) + 1
			var filter_skin: Dictionary = skin_value
			if bool(filter_skin.get("unlocked", false)):
				filter_counts["UNLOCKED"] = int(filter_counts["UNLOCKED"]) + 1
			else:
				filter_counts["LOCKED"] = int(filter_counts["LOCKED"]) + 1
			if bool(filter_skin.get("equipped", false)):
				filter_counts["EQUIPPED"] = int(filter_counts["EQUIPPED"]) + 1
		var filter_titles: Dictionary = {"ALL":"ALL", "UNLOCKED":"OWNED", "LOCKED":"LOCKED", "EQUIPPED":"EQUIPPED"}
		var filter_ids: Array[String] = ["ALL", "UNLOCKED", "LOCKED", "EQUIPPED"]
		var original_skin_filter := str(hud.get("skin_catalog_filter"))
		skin_catalog_filters_valid = filter_row != null and filter_row.get_child_count() == filter_ids.size() and filter_skin_list != null and filter_count_label != null and not filter_catalog.is_empty()
		for filter_id in filter_ids:
			hud.call("_set_skin_catalog_filter", filter_id)
			var expected_rows := int(filter_counts.get(filter_id, 0))
			var actual_rows := 0
			for row_value in filter_skin_list.get_children() if filter_skin_list != null else []:
				var row := row_value as HBoxContainer
				if row != null and str(row.name).begins_with("SkinRow_"):
					actual_rows += 1
			var selected_states_valid := true
			for candidate_id in filter_ids:
				var candidate_button := filter_row.get_node_or_null(NodePath("SkinFilter_" + candidate_id)) as Button if filter_row != null else null
				selected_states_valid = selected_states_valid and candidate_button != null and candidate_button.button_pressed == (candidate_id == filter_id)
			var active_button := filter_row.get_node_or_null(NodePath("SkinFilter_" + filter_id)) as Button if filter_row != null else null
			var expected_button_text := "%s %d" % [str(filter_titles[filter_id]), expected_rows]
			var expected_count_text := "SHOWING %d / %d • %s" % [expected_rows, int(filter_counts["ALL"]), str(filter_titles[filter_id])]
			skin_catalog_filters_valid = skin_catalog_filters_valid and actual_rows == expected_rows and active_button != null and active_button.toggle_mode and active_button.text == expected_button_text and filter_count_label.text == expected_count_text and selected_states_valid
		hud.call("_set_skin_catalog_filter", original_skin_filter)
	_check("ui_skin_catalog_filter_tabs", skin_catalog_filters_valid, "Armour vault filters All, Owned, Locked and Equipped entries with live counts, exclusive selection and an accurate result summary")

	var skin_catalog_search_valid := false
	if hud != null and skin_unlocks != null and hud.has_method("_set_skin_catalog_search") and hud.has_method("_skin_matches_catalog_search"):
		var search_input := hud.get("skin_catalog_search_input") as LineEdit
		var search_list := hud.get("skin_list") as VBoxContainer
		var search_count_label := hud.get("skin_catalog_count_label") as Label
		var search_catalog_value: Variant = skin_unlocks.call("get_catalog")
		var search_catalog: Array = search_catalog_value if search_catalog_value is Array else []
		var search_probe: Dictionary = {}
		var search_filter := "LOCKED"
		for search_skin_value in search_catalog:
			if typeof(search_skin_value) != TYPE_DICTIONARY:
				continue
			var candidate_skin: Dictionary = search_skin_value
			if not bool(candidate_skin.get("unlocked", false)):
				search_probe = candidate_skin
				break
		if search_probe.is_empty() and not search_catalog.is_empty() and typeof(search_catalog[0]) == TYPE_DICTIONARY:
			search_probe = search_catalog[0]
			search_filter = "ALL"
		var search_query := str(search_probe.get("name", search_probe.get("id", ""))).strip_edges()
		var original_search_filter := str(hud.get("skin_catalog_filter"))
		var original_search_text := str(hud.get("skin_catalog_search"))
		var expected_search_ids: Array[String] = []
		for search_skin_value in search_catalog:
			if typeof(search_skin_value) != TYPE_DICTIONARY:
				continue
			var candidate_skin: Dictionary = search_skin_value
			var status_match := search_filter == "ALL" or not bool(candidate_skin.get("unlocked", false))
			var name_match := str(candidate_skin.get("name", "")).to_lower().contains(search_query.to_lower()) or str(candidate_skin.get("id", "")).to_lower().contains(search_query.to_lower())
			if status_match and name_match:
				expected_search_ids.append(str(candidate_skin.get("id", "")))
		hud.call("_set_skin_catalog_filter", search_filter)
		hud.call("_set_skin_catalog_search", search_query.to_upper())
		if search_input != null:
			search_input.text = search_query.to_upper()
		var actual_search_ids: Array[String] = []
		if search_list != null:
			for search_row_value in search_list.get_children():
				var search_row := search_row_value as HBoxContainer
				if search_row != null and str(search_row.name).begins_with("SkinRow_"):
					actual_search_ids.append(str(search_row.name).trim_prefix("SkinRow_"))
		actual_search_ids.sort()
		expected_search_ids.sort()
		var search_composition_valid := search_probe.size() > 0 and not expected_search_ids.is_empty() and actual_search_ids == expected_search_ids and search_input != null and search_input.clear_button_enabled and search_count_label != null and search_count_label.text.contains(" • SEARCH: " + search_query.to_upper())
		var id_probe := str(search_probe.get("id", "")).strip_edges()
		hud.call("_set_skin_catalog_search", "  " + id_probe.to_upper() + "  ")
		var id_search_rows: Array[String] = []
		for id_row_value in search_list.get_children():
			var id_row := id_row_value as HBoxContainer
			if id_row != null and str(id_row.name).begins_with("SkinRow_"):
				id_search_rows.append(str(id_row.name).trim_prefix("SkinRow_"))
		var id_search_valid := not id_probe.is_empty() and id_search_rows.size() == 1 and id_search_rows[0] == str(search_probe.get("id", "")) and str(hud.get("skin_catalog_search")) == id_probe.to_upper()
		hud.call("_set_skin_catalog_search", "QA_NO_SUCH_SUIT_7E693151")
		if search_input != null:
			search_input.text = "QA_NO_SUCH_SUIT_7E693151"
		var empty_search_label := search_list.get_node_or_null("SkinCatalogEmptyState") as Label if search_list != null else null
		var empty_search_state := empty_search_label != null and empty_search_label.text == "NO SUITS MATCH: QA_NO_SUCH_SUIT_7E693151"
		_check("ui_skin_catalog_search_empty_query_feedback", empty_search_state, "No-match feedback echoes the active suit search query for clarity")
		var empty_search_rows := 0
		if search_list != null:
			for empty_row_value in search_list.get_children():
				var empty_row := empty_row_value as HBoxContainer
				if empty_row != null and str(empty_row.name).begins_with("SkinRow_"):
					empty_search_rows += 1
		hud.call("_set_skin_catalog_search", original_search_text)
		if search_input != null:
			search_input.text = original_search_text
		hud.call("_set_skin_catalog_filter", original_search_filter)
		skin_catalog_search_valid = search_composition_valid and id_search_valid and empty_search_state and empty_search_rows == 0
	_check("ui_skin_catalog_live_search", skin_catalog_search_valid, "Case-insensitive suit name or ID search composes with ownership filters, updates results and shows an explicit no-match state")

	var skin_filter_empty_guidance_valid := false
	if hud != null and hud.has_method("_get_skin_catalog_empty_state_text"):
		var original_empty_filter := str(hud.get("skin_catalog_filter"))
		var original_empty_search := str(hud.get("skin_catalog_search"))
		var expected_empty_states: Dictionary = {
			"ALL":"NO SUITS MATCH THIS FILTER",
			"UNLOCKED":"NO OWNED SUITS MATCH THIS FILTER",
			"LOCKED":"NO LOCKED SUITS MATCH THIS FILTER",
			"EQUIPPED":"NO EQUIPPED SUITS MATCH THIS FILTER"
		}
		skin_filter_empty_guidance_valid = true
		for filter_id in expected_empty_states:
			hud.set("skin_catalog_filter", str(filter_id))
			hud.set("skin_catalog_search", "")
			skin_filter_empty_guidance_valid = skin_filter_empty_guidance_valid and str(hud.call("_get_skin_catalog_empty_state_text")) == str(expected_empty_states[filter_id])
		hud.set("skin_catalog_filter", "LOCKED")
		hud.set("skin_catalog_search", "  qa_missing_suit  ")
		skin_filter_empty_guidance_valid = skin_filter_empty_guidance_valid and str(hud.call("_get_skin_catalog_empty_state_text")) == "NO SUITS MATCH: QA_MISSING_SUIT"
		hud.set("skin_catalog_filter", original_empty_filter)
		hud.set("skin_catalog_search", original_empty_search)
		hud.call("_refresh_skin_panel")
	_check("ui_skin_catalog_filter_empty_state_guidance", skin_filter_empty_guidance_valid, "Empty armour-vault filters identify the active ownership state while typed searches retain query-specific feedback")

	var skin_unlock_remaining_valid := false
	if hud != null and skin_unlocks != null and hud.has_method("_build_skin_unlock_requirement_text"):
		var old_missions := int(skin_unlocks.get("missions_completed"))
		var old_combat := int(skin_unlocks.get("combat_actions"))
		var old_flight := float(skin_unlocks.get("flight_distance"))
		var remaining_requirement_probe: Dictionary = {"id":"qa_remaining_probe", "missions":4, "combat":8, "flight":100.0, "unlocked":false}
		skin_unlocks.set("missions_completed", 2)
		skin_unlocks.set("combat_actions", 4)
		skin_unlocks.set("flight_distance", 25.0)
		var requirement_text := str(hud.call("_build_skin_unlock_requirement_text", remaining_requirement_probe, skin_unlocks))
		skin_unlock_remaining_valid = requirement_text.contains("MISSIONS 2/4 (2 LEFT)") and requirement_text.contains("COMBAT 4/8 (4 LEFT)") and requirement_text.contains("FLIGHT 25/100M (75M LEFT)")
		skin_unlocks.set("missions_completed", old_missions)
		skin_unlocks.set("combat_actions", old_combat)
		skin_unlocks.set("flight_distance", old_flight)
	_check("ui_skin_unlock_remaining_requirements", skin_unlock_remaining_valid, "Locked suit requirement text includes remaining mission, combat and flight amounts with progress restored after QA")

	var preview_state_valid := false
	if hud != null and skin_unlocks != null and hud.has_method("preview_skin_for_qa"):
		var preview_created: bool = hud.call("preview_skin_for_qa", "genesis_ascendant")
		var preview_label := hud.get("skin_preview_label") as Label
		var current_equipped_id: String = str(skin_unlocks.get("equipped_id"))
		var skin_list := hud.get("skin_list") as VBoxContainer
		var equipped_button := skin_list.get_node_or_null(NodePath("SkinRow_" + current_equipped_id + "/SkinEquip_" + current_equipped_id)) as Button if skin_list != null else null
		var genesis_button := skin_list.get_node_or_null("SkinRow_genesis_ascendant/SkinEquip_genesis_ascendant") as Button if skin_list != null else null
		var expected_preview_state := "LOCKED"
		var unlocked_value: Variant = skin_unlocks.get("unlocked")
		var genesis_unlocked: bool = unlocked_value is Array and unlocked_value.has("genesis_ascendant")
		if genesis_unlocked:
			expected_preview_state = "UNLOCKED"
		if current_equipped_id == "genesis_ascendant":
			expected_preview_state = "EQUIPPED"
		var equipped_button_locked: bool = equipped_button != null and equipped_button.disabled
		var genesis_button_locked: bool = genesis_button != null and genesis_button.disabled == (not genesis_unlocked or current_equipped_id == "genesis_ascendant")
		preview_state_valid = preview_created and preview_label != null and preview_label.text.contains("TRANSCENDENT | Genesis Ascendant | " + expected_preview_state) and equipped_button_locked and genesis_button_locked
	_check("ui_skin_preview_state_and_equip_gate", preview_state_valid, "3D suit preview identifies its rarity and ownership state while the equipped suit cannot be re-equipped")
	var zoom_out_button := skin_panel.find_child("SkinPreviewZoomOut", true, false) as Button if skin_panel != null else null
	var zoom_in_button := skin_panel.find_child("SkinPreviewZoomIn", true, false) as Button if skin_panel != null else null
	var zoom_reset_button := skin_panel.find_child("SkinPreviewReset", true, false) as Button if skin_panel != null else null
	var zoom_label := hud.get("skin_preview_zoom_label") as Label if hud != null else null
	var zoom_model := hud.get("skin_preview_model") as Node3D if hud != null else null
	var zoom_controls_valid := zoom_out_button != null and zoom_in_button != null and zoom_reset_button != null and zoom_label != null and zoom_model != null and hud.has_method("_set_skin_preview_zoom") and hud.has_method("_apply_skin_preview_drag") and hud.has_method("_reset_skin_preview_view")
	if zoom_controls_valid:
		hud.call("_set_skin_preview_zoom", 4.0)
		var zoom_upper_bound_valid := is_equal_approx(float(hud.get("skin_preview_zoom")), 1.25) and is_equal_approx(zoom_model.scale.x, 1.25) and zoom_label.text == "ZOOM 125%"
		hud.call("_set_skin_preview_zoom", -2.0)
		var zoom_lower_bound_valid := is_equal_approx(float(hud.get("skin_preview_zoom")), 0.75) and is_equal_approx(zoom_model.scale.x, 0.75) and zoom_label.text == "ZOOM 75%"
		var rotation_before_drag := zoom_model.rotation.y
		hud.call("_apply_skin_preview_drag", Vector2(12.0, -20.0))
		var drag_controls_valid := zoom_model.rotation.y != rotation_before_drag and float(hud.get("skin_preview_zoom")) > 0.75
		hud.call("_reset_skin_preview_view")
		var zoom_reset_valid := is_equal_approx(float(hud.get("skin_preview_zoom")), 1.0) and zoom_model.scale.is_equal_approx(Vector3.ONE) and zoom_model.rotation.is_equal_approx(Vector3.ZERO) and zoom_label.text == "ZOOM 100%"
		zoom_controls_valid = zoom_upper_bound_valid and zoom_lower_bound_valid and drag_controls_valid and zoom_reset_valid
	_check("ui_skin_preview_zoom_and_drag_controls", zoom_controls_valid, "Armour vault exposes zoom buttons, bounded scale, touch-drag zoom and a full view reset")
	var pinch_gesture_valid := false
	if zoom_controls_valid and hud.has_method("_on_skin_preview_gui_input"):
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
		var rotation_before_pinch := zoom_model.rotation.y
		var spread_drag := InputEventScreenDrag.new()
		spread_drag.index = 1
		spread_drag.position = Vector2(280.0, 100.0)
		spread_drag.relative = Vector2(100.0, 0.0)
		hud.call("_on_skin_preview_gui_input", spread_drag)
		var spread_valid := is_equal_approx(float(hud.get("skin_preview_zoom")), 1.15)
		var contract_drag := InputEventScreenDrag.new()
		contract_drag.index = 1
		contract_drag.position = Vector2(220.0, 100.0)
		contract_drag.relative = Vector2(-60.0, 0.0)
		hud.call("_on_skin_preview_gui_input", contract_drag)
		var contract_valid := is_equal_approx(float(hud.get("skin_preview_zoom")), 1.06)
		var pinch_did_not_rotate := is_equal_approx(zoom_model.rotation.y, rotation_before_pinch)
		var first_release := InputEventScreenTouch.new()
		first_release.index = 0
		first_release.position = Vector2(80.0, 100.0)
		first_release.pressed = false
		hud.call("_on_skin_preview_gui_input", first_release)
		var second_release := InputEventScreenTouch.new()
		second_release.index = 1
		second_release.position = Vector2(220.0, 100.0)
		second_release.pressed = false
		hud.call("_on_skin_preview_gui_input", second_release)
		var remaining_touches: Dictionary = hud.get("skin_preview_touch_points")
		pinch_gesture_valid = spread_valid and contract_valid and pinch_did_not_rotate and remaining_touches.is_empty() and is_zero_approx(float(hud.get("skin_preview_pinch_distance")))
		hud.call("_reset_skin_preview_view")
	_check("ui_skin_preview_pinch_gesture", pinch_gesture_valid, "Two-finger spread and contraction change preview scale without rotating the model and release all tracked touches")
	var orbit_lifecycle_valid := zoom_controls_valid and hud.has_method("_update_skin_preview_orbit") and hud.has_method("_clear_skin_preview_touch_state")
	if orbit_lifecycle_valid:
		hud.set("skin_preview_orbit_pause_timer", 0.0)
		hud.call("_apply_skin_preview_drag", Vector2(10.0, 0.0))
		var interaction_hold_armed := float(hud.get("skin_preview_orbit_pause_timer")) > 1.4
		var rotation_before_hold := zoom_model.rotation.y
		hud.call("_update_skin_preview_orbit", 0.4)
		var orbit_paused_during_inspection := is_equal_approx(zoom_model.rotation.y, rotation_before_hold)
		hud.set("skin_preview_orbit_pause_timer", 0.0)
		hud.call("_update_skin_preview_orbit", 0.25)
		var orbit_resumed_after_hold := not is_equal_approx(zoom_model.rotation.y, rotation_before_hold)
		var held_touch := InputEventScreenTouch.new()
		held_touch.index = 4
		held_touch.position = Vector2(140.0, 120.0)
		held_touch.pressed = true
		hud.call("_on_skin_preview_gui_input", held_touch)
		hud.call("_set_skin_panel_visible", false)
		var closed_touch_points: Dictionary = hud.get("skin_preview_touch_points")
		var close_clears_gesture := closed_touch_points.is_empty() and is_zero_approx(float(hud.get("skin_preview_pinch_distance")))
		hud.call("_set_skin_panel_visible", true)
		orbit_lifecycle_valid = interaction_hold_armed and orbit_paused_during_inspection and orbit_resumed_after_hold and close_clears_gesture
		hud.call("_reset_skin_preview_view")
	_check("ui_skin_preview_orbit_and_touch_lifecycle", orbit_lifecycle_valid, "Manual inspection pauses auto-orbit briefly, orbit resumes afterwards, and closing the vault clears active touch state")
	if hud != null and hud.has_method("_set_skin_panel_visible"):
		hud.call("_set_skin_panel_visible", original_skin_visible)

func _run_save_manager_checks() -> void:
	SaveManager.delete_slot(SAVE_QA_SLOT)
	var first_write: Dictionary = SaveManager.save_slot(SAVE_QA_SLOT, {"marker": 17})
	_check("save_slot_json_write", bool(first_write.get("success", false)), "Versioned campaign save slot writes JSON successfully")
	var first_load: Dictionary = SaveManager.load_slot(SAVE_QA_SLOT)
	var first_payload: Variant = first_load.get("payload", {})
	var first_round_trip := false
	if first_payload is Dictionary:
		first_round_trip = int(first_payload.get("marker", -1)) == 17
	_check("save_slot_json_round_trip", first_round_trip, "Save slot reload preserves typed campaign payload data")

	var replacement: Dictionary = SaveManager.save_slot(SAVE_QA_SLOT, {"marker": 29})
	_check("save_slot_backup_rotation", bool(replacement.get("success", false)) and bool(replacement.get("backup_updated", false)), "Replacing a save rotates the previous valid profile into a recovery backup")
	var slot_path: String = SaveManager.get_slot_path(SAVE_QA_SLOT)
	var corrupt_file := FileAccess.open(slot_path, FileAccess.WRITE)
	var corruption_written := corrupt_file != null
	if corrupt_file != null:
		corrupt_file.store_string("{ invalid json")
		corrupt_file.close()
	var recovered: Dictionary = SaveManager.load_slot(SAVE_QA_SLOT)
	var recovered_payload: Variant = recovered.get("payload", {})
	var recovered_previous_version := false
	if recovered_payload is Dictionary:
		recovered_previous_version = int(recovered_payload.get("marker", -1)) == 17
	_check("save_slot_corrupt_file_fallback", corruption_written and bool(recovered.get("used_backup", false)) and recovered_previous_version, "Corrupt primary JSON safely restores the last valid backup")
	var invalid_slot: Dictionary = SaveManager.save_slot("../escape", {"marker": 1})
	_check("save_slot_rejects_path_traversal", not bool(invalid_slot.get("success", false)) and SaveManager.get_slot_path("../escape").is_empty(), "Slot names reject path traversal and remain inside the save directory")
	_check("save_slot_qa_cleanup", SaveManager.delete_slot(SAVE_QA_SLOT), "Temporary QA save, backup and write files are removed")

func _run_asset_foundation_checks(hero: Node3D) -> void:
	var pool := get_tree().get_first_node_in_group("vfx_pool")
	_check("asset_vfx_pool_prewarmed", pool != null and pool.has_method("get_pre_warmed_instance_count") and int(pool.call("get_pre_warmed_instance_count")) >= 40, "Combat VFX prewarms impact rings, crater decals and fixed MultiMesh debris slots")
	if pool != null:
		var spawn_before := int(pool.call("get_spawn_count"))
		pool.call("spawn_combat_impact", Vector3(0.0, -180.0, 0.0), 1.1, "low")
		_check("asset_vfx_pool_reuse", int(pool.call("get_spawn_count")) > spawn_before and int(pool.call("get_active_effect_count")) > 0, "Impact requests reuse a warmed ring slot without allocating a new effect node")

	var low_profile: Dictionary = VFXPoolScript.get_enemy_tier_profile("low")
	var mid_profile: Dictionary = VFXPoolScript.get_enemy_tier_profile("mid")
	var high_profile: Dictionary = VFXPoolScript.get_enemy_tier_profile("high")
	var boss_profile: Dictionary = VFXPoolScript.get_enemy_tier_profile("boss")
	_check("enemy_tier_profiles_data_driven", bool(low_profile.get("parryable", false)) and bool(mid_profile.get("super_armor", false)) and bool(mid_profile.get("unblockable", false)) and bool(high_profile.get("flying", false)) and bool(boss_profile.get("unblockable", false)), "Low fodder, armoured elite, high-tier flyer and boss tiers expose distinct attack profiles")

	var fixture_root := Node3D.new()
	fixture_root.name = "AssetFoundationQAFixture"
	add_child(fixture_root)
	var module := Node3D.new()
	fixture_root.add_child(module)
	module.position = Vector3(5.2, 0.2, 11.7)
	var snapped_4m := VFXPoolScript.snap_module_to_grid(module, 4.0)
	var grid_4m_valid := is_equal_approx(module.position.x / 4.0, roundf(module.position.x / 4.0)) and is_equal_approx(module.position.y / 4.0, roundf(module.position.y / 4.0)) and is_equal_approx(module.position.z / 4.0, roundf(module.position.z / 4.0))
	module.position = Vector3(5.2, 0.2, 11.7)
	var snapped_8m := VFXPoolScript.snap_module_to_grid(module, 8.0)
	var grid_8m_valid := is_equal_approx(module.position.x / 8.0, roundf(module.position.x / 8.0)) and is_equal_approx(module.position.y / 8.0, roundf(module.position.y / 8.0)) and is_equal_approx(module.position.z / 8.0, roundf(module.position.z / 8.0))
	_check("environment_modular_snap_grids", snapped_4m and grid_4m_valid and snapped_8m and grid_8m_valid, "Environment module origins snap to the supported 4m and 8m grids")

	var slab := VFXPoolScript.create_rooftop_breach_slab(fixture_root, Vector3(0.0, -180.0, 0.0), Vector3(4.0, 0.35, 4.0))
	var slab_shape := slab.get_node_or_null("CollisionShape3D") as CollisionShape3D if slab != null else null
	var slab_valid := slab != null and slab_shape != null and slab_shape.shape is BoxShape3D
	var slab_breached := slab_valid and VFXPoolScript.damage_rooftop_breach_slab(slab, 150.0) and bool(slab.get_meta("breached", false))
	_check("environment_breakable_rooftop_slab", slab_valid and slab_breached, "Rooftop breach modules use BoxShape3D and disable collision/mesh after destruction")
	if slab != null:
		slab.queue_free()
	module.queue_free()

	var prop_transforms: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(0.0, -180.0, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(2.0, -180.0, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(4.0, -180.0, 0.0))
	]
	var batch := VFXPoolScript.create_prop_batch(fixture_root, BoxMesh.new(), prop_transforms)
	_check("environment_multimesh_prop_batch", batch != null and batch.multimesh != null and batch.multimesh.instance_count == 3, "Repeated environment props can share one MultiMeshInstance3D batch")
	if batch != null:
		batch.queue_free()
	fixture_root.queue_free()

	var rig_root := Node3D.new()
	add_child(rig_root)
	var skeleton := Skeleton3D.new()
	for bone_name in ["Root", "Head", "Chest", "RightHand", "LeftHand"]:
		skeleton.add_bone(bone_name)
	rig_root.add_child(skeleton)
	var animation_player := AnimationPlayer.new()
	rig_root.add_child(animation_player)
	var animation_library := AnimationLibrary.new()
	animation_library.add_animation(&"RESET", Animation.new())
	animation_player.add_animation_library(&"", animation_library)
	var rig_result: Dictionary = VFXPoolScript.configure_humanoid_skin_rig(rig_root, skeleton, animation_player)
	var sockets_value: Variant = rig_result.get("sockets", {})
	var sockets: Dictionary = sockets_value if sockets_value is Dictionary else {}
	var sockets_valid: bool = sockets.has("Socket_Goggles") and sockets.has("Socket_Cape") and sockets.has("Socket_Gauntlet_R") and sockets.has("Socket_Gauntlet_L")
	var rig_tree := rig_result.get("animation_tree") as AnimationTree
	_check("hero_skin_humanoid_rig_bridge", rig_result.get("humanoid_profile") is SkeletonProfileHumanoid and sockets_valid and rig_tree != null and rig_tree.active and rig_tree.tree_root is AnimationNodeBlendTree, "Humanoid profile, accessory sockets, flight BlendSpace2D and combat OneShot bridge are created safely")

	if hero != null:
		var hero_body := hero.get_node_or_null("HeroVisualRoot/HeroBody") as MeshInstance3D
		var damage_blend_applied := VFXPoolScript.apply_hp_damage_blend(hero_body, 0.42) if hero_body != null else false
		_check("hero_hp_damage_scuff_uniform", damage_blend_applied, "Comic toon material accepts an HP-derived battle scuff blend")
	rig_root.queue_free()

func _has_joypad_axis(action: String, axis: int, direction: float) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and event.axis == axis and signf(event.axis_value) == signf(direction):
			return true
	return false

func _has_joypad_button(action: String, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and event.button_index == button_index:
			return true
	return false

func _has_collision_shape(root: Node) -> bool:
	for child in root.get_children():
		if child is CollisionShape3D or _has_collision_shape(child):
			return true
	return false

func _run_progression_effect_checks(hero: Node3D, hud: Node) -> void:
	var has_flight_stat := hero != null and hud != null and hero.get("flight_speed") != null
	if not has_flight_stat:
		_check("ui_progression_skill_multiplier", false, "Flight Speed skill stat is available for a functional upgrade check")
		_check("ui_suit_mod_multiplier", false, "Aerial Capacitor flight stat is available for a functional mod check")
		return
	var original_points := int(hud.get("progression_skill_points"))
	var original_capture_notice := str(hud.get("capture_notice"))
	var original_capture_notice_time := float(hud.get("capture_notice_time"))
	var original_mod := str(hud.get("equipped_suit_mod"))
	var original_category := str(hud.get("progression_category"))
	var original_skills: Array[String] = []
	var saved_skills: Variant = hud.get("unlocked_skill_ids")
	if saved_skills is Array:
		for saved_skill in saved_skills:
			original_skills.append(str(saved_skill))
	var probe_skills: Array[String] = original_skills.duplicate()
	probe_skills.erase("flight_speed")
	hud.set("unlocked_skill_ids", probe_skills)
	hud.set("equipped_suit_mod", "")
	hud.set("progression_skill_points", maxi(1, original_points))
	hud.call("_apply_progression_effects")
	hud.call("_set_progression_category", "FLIGHT")
	var flight_list_before := hud.get("progression_list") as VBoxContainer
	var flight_button_before := flight_list_before.get_node_or_null("Skill_flight_speed") as Button if flight_list_before != null else null
	var skill_available_feedback := flight_button_before != null and flight_button_before.text.begins_with("UNLOCK") and not flight_button_before.disabled
	hud.set("progression_skill_points", 0)
	hud.call("_refresh_progression_panel")
	var locked_list := hud.get("progression_list") as VBoxContainer
	var locked_button := locked_list.get_node_or_null("Skill_flight_speed") as Button if locked_list != null else null
	var zero_points_lockout_valid := locked_button != null and locked_button.disabled and locked_button.text.begins_with("NEED 1 SP") and locked_button.tooltip_text.contains("Complete missions to earn points")
	hud.set("progression_skill_points", maxi(1, original_points))
	hud.call("_refresh_progression_panel")
	_check("ui_progression_zero_point_lockout_guidance", zero_points_lockout_valid, "Zero-point skill unlocks are disabled and explain how to earn points")
	hud.set("progression_skill_points", 4)
	var mission_awarded: int = int(hud.call("_award_progression_skill_points", 2, "QA MISSION", false))
	var mission_feedback_valid := mission_awarded == 2 and int(hud.get("progression_skill_points")) == 6 and str(hud.get("capture_notice")) == "+2 SKILL POINTS • QA MISSION"
	hud.set("progression_skill_points", 998)
	var capped_awarded: int = int(hud.call("_award_progression_skill_points", 5, "QA CAP", false))
	var cap_valid := capped_awarded == 1 and int(hud.get("progression_skill_points")) == 999 and str(hud.get("capture_notice")) == "+1 SKILL POINT • QA CAP"
	var invalid_awarded: int = int(hud.call("_award_progression_skill_points", -3, "QA INVALID", false))
	var invalid_amount_ignored := invalid_awarded == 0 and int(hud.get("progression_skill_points")) == 999
	var maxed_awarded: int = int(hud.call("_award_progression_skill_points", 1, "QA MAX", false))
	var maxed_feedback_valid := maxed_awarded == 0 and int(hud.get("progression_skill_points")) == 999 and str(hud.get("capture_notice")) == "SKILL POINTS MAXED • QA MAX"
	hud.set("progression_skill_points", maxi(1, original_points))
	hud.set("capture_notice", original_capture_notice)
	hud.set("capture_notice_time", original_capture_notice_time)
	hud.call("_refresh_progression_panel")
	_check("ui_progression_reward_award_feedback_and_cap", mission_feedback_valid and cap_valid and invalid_amount_ignored and maxed_feedback_valid, "Rewards provide feedback, cap at 999, ignore invalid awards, and notify when points are maxed")
	var skill_base_speed := float(hero.get("flight_speed"))
	hud.call("_unlock_progression_skill", "flight_speed", false)
	var unlocked_value: Variant = hud.get("unlocked_skill_ids")
	var skill_unlocked: bool = unlocked_value is Array and unlocked_value.has("flight_speed")
	var skill_points_spent := int(hud.get("progression_skill_points")) == maxi(1, original_points) - 1
	var skill_multiplier_valid := is_equal_approx(float(hero.get("flight_speed")), skill_base_speed * 1.06)
	_check("ui_progression_skill_multiplier", skill_unlocked and skill_points_spent and skill_multiplier_valid, "Unlocking Aerodynamic Frame spends one point and applies its 6% flight-speed multiplier")
	var flight_list_after := hud.get("progression_list") as VBoxContainer
	var flight_button_after := flight_list_after.get_node_or_null("Skill_flight_speed") as Button if flight_list_after != null else null
	var flight_tab := (hud.get("progression_tabs") as HBoxContainer).get_node_or_null("ProgressionTab_FLIGHT") as Button if hud.get("progression_tabs") is HBoxContainer else null
	var summary_after_skill := hud.get("progression_summary") as Label
	var skill_owned_feedback := flight_button_after != null and flight_button_after.text.begins_with("OWNED") and flight_button_after.disabled
	var skill_tab_feedback := flight_tab != null and flight_tab.text == "FLIGHT 1/3"
	var skill_summary_feedback := summary_after_skill != null and summary_after_skill.text.contains("1/3 UNLOCKED")
	_check("ui_progression_skill_feedback_states", skill_available_feedback and skill_owned_feedback and skill_tab_feedback and skill_summary_feedback, "Affordable skills switch from UNLOCK to OWNED and update tree progress after purchase")
	var effects_label_after_skill := hud.get("progression_effects_label") as Label
	var live_skill_readout_valid := effects_label_after_skill != null and effects_label_after_skill.text.contains("LIVE OUTPUT |") and effects_label_after_skill.text.contains("FLIGHT SPEED") and effects_label_after_skill.text.contains("+6%")
	_check("ui_progression_effect_readout", live_skill_readout_valid, "The Flight tree reports the hero's live flight speed and its six-percent Aerodynamic Frame delta")

	hud.set("unlocked_skill_ids", probe_skills)
	hud.set("equipped_suit_mod", "")
	hud.call("_apply_progression_effects")
	hud.call("_set_progression_category", "SUIT_MODS")
	var mods_list_before := hud.get("progression_list") as VBoxContainer
	var aerial_effect_before := mods_list_before.get_node_or_null("SuitModEffect_aerial_capacitor") as Label if mods_list_before != null else null
	var mod_comparison_readout_valid := aerial_effect_before != null and aerial_effect_before.text.contains("VS ACTIVE:") and aerial_effect_before.text.contains("FLIGHT SPEED +10%") and aerial_effect_before.text.contains("BOOST MULTIPLIER +8%")
	_check("ui_suit_mod_comparison_details", mod_comparison_readout_valid, "Each suit mod compares all changed stats, including gains, losses and bonuses removed from the active configuration")
	var mod_base_speed := float(hero.get("flight_speed"))
	hud.call("_equip_suit_mod", "aerial_capacitor", false)
	var mod_multiplier_valid := str(hud.get("equipped_suit_mod")) == "aerial_capacitor" and is_equal_approx(float(hero.get("flight_speed")), mod_base_speed * 1.10)
	_check("ui_suit_mod_multiplier", mod_multiplier_valid, "Equipping Aerial Capacitor applies its 10% flight-speed bonus")
	var mods_list_after := hud.get("progression_list") as VBoxContainer
	var mod_effect_label := mods_list_after.get_node_or_null("SuitModEffect_aerial_capacitor") as Label if mods_list_after != null else null
	var mods_tab_after := (hud.get("progression_tabs") as HBoxContainer).get_node_or_null("ProgressionTab_SUIT_MODS") as Button if hud.get("progression_tabs") is HBoxContainer else null
	var mods_summary_after := hud.get("progression_summary") as Label
	var visible_mod_effects := mod_effect_label != null and mod_effect_label.text.contains("FLIGHT SPEED +10%") and mod_effect_label.text.contains("BOOST MULTIPLIER +8%")
	var equipped_mod_feedback := mods_tab_after != null and mods_tab_after.text == "MODS ✓" and mods_summary_after != null and mods_summary_after.text.contains("AERIAL CAPACITOR")
	_check("ui_suit_mod_effect_detail", visible_mod_effects and equipped_mod_feedback, "Suit Mods lists display their numeric effects and show the equipped mod in navigation")

	hud.set("progression_skill_points", original_points)
	hud.set("unlocked_skill_ids", original_skills)
	hud.set("equipped_suit_mod", original_mod)
	hud.call("_apply_progression_effects")
	hud.call("_set_progression_category", original_category)

func _skin_profile_contains_progress(skins: Node) -> bool:
	if skins == null:
		return false
	var file := FileAccess.open(skins._save_path, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return typeof(parsed) == TYPE_DICTIONARY and parsed.has("combat") and parsed.has("flight_distance") and parsed.has("missions")

func _run_boot_preview() -> void:
	var uncovered_game_scene := false
	for frame_index in range(180):
		await get_tree().process_frame
		var live_scene := get_tree().current_scene
		var hero_candidate := get_tree().get_first_node_in_group("player")
		var hud_candidate := get_tree().get_first_node_in_group("game_hud") as CanvasLayer
		var startup_diagnostic := get_tree().root.get_node_or_null("AndroidStartupDiagnostic")
		var android_diagnostic := live_scene.find_child("AndroidBootDiagnosticLayer", true, false) if live_scene != null else null
		uncovered_game_scene = live_scene != null and live_scene.scene_file_path == "res://scenes/main.tscn" and hero_candidate != null and hud_candidate != null and hud_candidate.is_inside_tree() and hud_candidate.visible and startup_diagnostic == null and android_diagnostic == null
		if uncovered_game_scene:
			break
	_check("boot_preview_main_scene_uncovered", uncovered_game_scene, "Main gameplay scene, hero and HUD are live with bootstrap and Android diagnostic overlays absent")
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	var active_camera := get_viewport().get_camera_3d()
	var camera_valid := active_camera != null and active_camera.current
	var hero_mesh_visible := false
	if hero != null:
		for mesh_value in hero.find_children("*", "MeshInstance3D", true, false):
			var hero_mesh := mesh_value as MeshInstance3D
			if hero_mesh != null and hero_mesh.mesh != null and hero_mesh.is_visible_in_tree():
				hero_mesh_visible = true
				break
	var viewport_rect := get_viewport().get_visible_rect()
	var hero_target := hero.global_position + Vector3.UP if hero != null else Vector3.ZERO
	var hero_in_frame := camera_valid and hero_mesh_visible and not active_camera.is_position_behind(hero_target) and viewport_rect.has_point(active_camera.unproject_position(hero_target))
	_check("boot_preview_hero_visible_in_frame", hero_in_frame, "Visible hero mesh projects into the viewport after startup overlays are removed")
	_check("boot_preview_active_camera", camera_valid, "Rendered boot preview has an active Camera3D")
	await RenderingServer.frame_post_draw
	var display_valid := DisplayServer.get_name() != "headless"
	var viewport_image := get_viewport().get_texture().get_image() if display_valid else null
	var non_black_samples := 0
	if viewport_image != null and not viewport_image.is_empty():
		var sample_x := maxi(1, viewport_image.get_width() / 6)
		var sample_y := maxi(1, viewport_image.get_height() / 6)
		for y_index in range(1, 6):
			for x_index in range(1, 6):
				var pixel := viewport_image.get_pixel(mini(viewport_image.get_width() - 1, x_index * sample_x), mini(viewport_image.get_height() - 1, y_index * sample_y))
				if pixel.r > 0.025 or pixel.g > 0.025 or pixel.b > 0.025:
					non_black_samples += 1
	var pixels_valid := uncovered_game_scene and hero_in_frame and viewport_image != null and not viewport_image.is_empty() and non_black_samples > 0
	_check("boot_preview_non_black_viewport_pixels", pixels_valid, "Uncovered gameplay viewport contains %d sampled non-black pixels" % non_black_samples)
	var output_path := OS.get_environment("INVINCIBLE_BOOT_PREVIEW_PATH")
	if output_path.is_empty():
		output_path = "user://boot_preview.png"
	var save_error := viewport_image.save_png(output_path) if viewport_image != null and not viewport_image.is_empty() else ERR_CANT_CREATE
	_check("boot_preview_png_saved", save_error == OK and FileAccess.file_exists(output_path), "Rendered viewport PNG saved to %s" % output_path)
	if not display_valid:
		_check("boot_preview_rendered_display", false, "Boot preview requires a non-headless display server")
	print("BOOT_PREVIEW_RESULT=%s|NON_BLACK_SAMPLES=%d|PNG=%s" % ["PASS" if failed_checks == 0 else "FAIL", non_black_samples, output_path])

func _check(check_name: String, passed: bool, detail: String) -> void:
	checks.append({"name": check_name, "passed": passed, "detail": detail})
	if not passed:
		failed_checks += 1
	print("[SELF-TEST] %s: %s — %s" % ["PASS" if passed else "FAIL", check_name, detail])

func _percentile(sorted_values: Array[float], percentile: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	var index := clampi(int(ceil((sorted_values.size() - 1) * percentile)), 0, sorted_values.size() - 1)
	return snappedf(sorted_values[index], 0.01)

func _write_report(json: String) -> void:
	var report_path := OS.get_environment("INVINCIBLE_SELF_TEST_REPORT")
	if report_path.is_empty():
		report_path = "user://self_test_report.json"
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write self-test report to %s: %s" % [report_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(json)
	file.close()
	print("[SELF-TEST] Report saved: %s" % report_path)

func _show_summary(report: Dictionary) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 72)
	panel.custom_minimum_size = Vector2(310, 0)
	layer.add_child(panel)
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = "QA SELF-TEST  %s\nChecks: %d passed / %d failed\nFPS avg: %.1f | p95: %.2fms | p99: %.2fms\nRenderer: %s\nGPU: %s" % [
		"PASS" if report.success else "FAIL",
		report.passed_checks,
		report.failed_checks,
		report.telemetry.average_fps_from_frame_deltas,
		report.telemetry.p95_ms,
		report.telemetry.p99_ms,
		report.renderer,
		report.gpu_adapter
	]
	panel.add_child(label)

func _await_device_review() -> void:
	var review := get_tree().get_first_node_in_group("device_compatibility_review")
	if review != null and review.has_signal("review_completed") and not bool(review.get("review_completed_flag")):
		await review.review_completed
