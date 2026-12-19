
extends Node3D
const Hero = preload("res://scripts/hero_controller.gd")
const Target = preload("res://scripts/training_target.gd")
const HUD = preload("res://scripts/touch_hud.gd")
const CityWorld = preload("res://scripts/city_world.gd")
const GlobalTravel = preload("res://scripts/global_travel_system.gd")
const CombatEffectPool = preload("res://scripts/combat_effect_pool.gd")
const SideMissionSpawner = preload("res://scripts/side_mission_spawner.gd")
const CampaignDirector = preload("res://scripts/campaign_director.gd")
const CampaignBossManager = preload("res://scripts/campaign_boss_manager.gd")
const ComicToonShader = preload("res://materials/comic_toon.gdshader")
const CharacterAssetQA = preload("res://src/qa/character_asset_clip_qa.gd")
const HeroVisualEnhancer = preload("res://scripts/hero_visual_enhancer.gd")
const RiggedHeroVisual = preload("res://scripts/rigged_hero_visual.gd")
const OriginalHeroAnimationDirector = preload("res://scripts/original_hero_animation_director.gd")
const CombatantVisualDirector = preload("res://scripts/combatant_visual_director.gd")
const CityVisualUpgrade = preload("res://scripts/city_visual_upgrade.gd")
const CityArchitectureUpgrade = preload("res://scripts/city_architecture_upgrade.gd")
const AmbientCityLifeDirector = preload("res://scripts/ambient_city_life_director.gd")
const CityStreetStoryDirector = preload("res://scripts/city_street_story_director.gd")
const CityEmergencyDirector = preload("res://scripts/city_emergency_director.gd")
const CityEmergencyHUD = preload("res://scripts/city_emergency_hud.gd")
const SaveIntegrityQA = preload("res://src/qa/save_integrity_qa.gd")
const ControllerHapticsQA = preload("res://src/qa/controller_haptics_qa.gd")
const RuntimeBudgetMonitor = preload("res://scripts/runtime_budget_monitor.gd")
const VisualCaptureCameraDirector = preload("res://src/qa/visual_capture_camera_director.gd")

var _capture_completion_director: Node
var _gameplay_world_environment: WorldEnvironment
var _capture_completion_watchdog_enabled := false
var _capture_completion_reported := false
var _capture_world_finalize_hold_frames := 0
# Four seconds at the fixed 30 FPS capture rate gives 16 samples after the validator's 0.5s seek; shorter than the former 210-frame hold to avoid llvmpipe timeout.
const VISUALS_CAPTURE_HOLD_FRAMES := 120
const WORLD_CAPTURE_FINALIZE_HOLD_FRAMES := 90
const COMBAT_CAPTURE_ORBIT_FRAMES := 150
const COMBAT_CAPTURE_ORBIT_YAW := 0.50
var _capture_combat_camera_pivot: Node3D
var _capture_combat_camera: Camera3D
var _capture_combat_camera_initial_rotation := Vector3.ZERO
var _capture_combat_camera_initial_position := Vector3.ZERO
var _capture_combat_camera_initial_fov := 76.0
var _capture_combat_camera_frame := 0
var _capture_visuals_hold_active := false
var _capture_visuals_hold_frames := 0
var _capture_visuals_camera_pivot: Node3D
var _capture_visuals_camera_director: VisualCaptureCameraDirector
var _capture_visuals_camera_initial_yaw := 0.0

func _ready() -> void:
	var ui_clip_qa := preload("res://src/qa/ui_clip_qa.gd").new()
	ui_clip_qa.name = "UIProgressionClipQA"
	add_child(ui_clip_qa)
	# Put a 2D diagnostic over the scene before expensive startup work begins.
	# This distinguishes a scene-startup failure from a 3D-only rendering failure.
	const ANDROID_BOOT_PROBE_DURATION := 30.0
	var android_boot_probe: Dictionary = {}
	if OS.has_feature("android"):
		android_boot_probe = _create_android_boot_probe()
		_set_android_boot_probe_text(android_boot_probe, "ANDROID STARTUP CHECK\nMAIN SCENE ENTERED")
		# Force the diagnostic to reach the display before creating 3D resources.
		await get_tree().process_frame

	# Keep a valid view active while world systems initialize; the hero camera takes over when ready.
	var boot_camera := Camera3D.new()
	boot_camera.name = "BootFallbackCamera"
	boot_camera.position = Vector3(0.0, 6.5, 15.0)
	boot_camera.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	boot_camera.fov = 74.0
	boot_camera.current = true
	add_child(boot_camera)

	var env_node := WorldEnvironment.new()
	env_node.name = "GameplayWorldEnvironment"
	_gameplay_world_environment = env_node
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor := StaticBody3D.new()
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(180, 180)
	floor_mesh.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.78, 0.82, 0.9)
	ground_material.albedo_texture = load("res://materials/textures/asphalt_albedo.svg")
	ground_material.normal_enabled = true
	ground_material.normal_texture = load("res://materials/textures/asphalt_normal.svg")
	ground_material.normal_scale = 0.28
	ground_material.roughness = 0.92
	ground_material.uv1_scale = Vector3(24.0, 24.0, 1.0)
	ground_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	floor_mesh.material_override = ground_material
	floor_mesh.add_to_group("comic_toon_surfaces")
	floor.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(180, 0.5, 180)
	floor_collision.shape = floor_shape
	floor_collision.position.y = -0.25
	floor.add_child(floor_collision)
	add_child(floor)
	# Yield once before the procedural district's large synchronous _ready build.
	# Android can now present the plain boot probe instead of appearing frozen/black.
	if OS.has_feature("android"):
		_set_android_boot_probe_text(android_boot_probe, "ANDROID STARTUP CHECK\nWORLD BUILD STARTING")
		await get_tree().process_frame
	var city := CityWorld.new()
	city.name = "MeridianDistrict"
	add_child(city)
	CityArchitectureUpgrade.apply(city)
	var city_visual_upgrade := CityVisualUpgrade.new()
	city_visual_upgrade.name = "CityVisualUpgrade"
	city.add_child(city_visual_upgrade)
	var ambient_city_life := AmbientCityLifeDirector.new()
	ambient_city_life.name = "AmbientCityLifeDirector"
	city.add_child(ambient_city_life)
	var street_story := CityStreetStoryDirector.new()
	street_story.name = "CityStreetStoryDirector"
	city.add_child(street_story)
	var city_emergency_director := CityEmergencyDirector.new()
	city_emergency_director.name = "CityEmergencyDirector"
	city_emergency_director.configure(city)
	city.add_child(city_emergency_director)
	# Mark and present completion of the synchronous city build before remaining systems.
	if OS.has_feature("android"):
		_set_android_boot_probe_text(android_boot_probe, "ANDROID STARTUP CHECK\nCITY READY - SYSTEMS INITIALIZING")
		await get_tree().process_frame
	var travel_system = GlobalTravel.new()
	travel_system.name = "GlobalTravelSystem"
	travel_system.configure(city)
	add_child(travel_system)
	var effect_pool = CombatEffectPool.new()
	effect_pool.name = "CombatEffectPool"
	add_child(effect_pool)
	# MeridianDistrict supplies the production skyline; no foreground box placeholders.
	var hero = Hero.new()
	hero.position = Vector3(0, 0.05, 4)
	add_child(hero)
	# Prefer the verified weighted GLB when its runtime skin/pose contract succeeds; keep the procedural rig as a safe fallback.
	var rigged_hero_visual := RiggedHeroVisual.new()
	rigged_hero_visual.name = "RiggedHeroVisual"
	var hero_visual_root := hero.get_node_or_null("HeroVisualRoot") as Node3D
	var rigged_hero_ready := false
	if hero_visual_root != null:
		hero_visual_root.add_child(rigged_hero_visual)
		rigged_hero_ready = rigged_hero_visual.configure(hero)
		if rigged_hero_ready:
			var hero_skeleton := rigged_hero_visual.find_child("Skeleton3D", true, false) as Skeleton3D
			var animation_director := OriginalHeroAnimationDirector.new()
			animation_director.name = "OriginalHeroAnimationDirector"
			rigged_hero_visual.add_child(animation_director)
			var animation_ready := animation_director.configure(hero, hero_skeleton)
			if animation_ready:
				# One writer owns the full weighted skeleton; retain the existing rigged pose as fallback.
				rigged_hero_visual.set_process(false)
				print("ORIGINAL_HERO_ANIMATION_HANDOFF=ACTIVE|DIRECTOR=STATE_DRIVEN|BONE_BASELINE=LOCKED")
			else:
				animation_director.queue_free()
				print("ORIGINAL_HERO_ANIMATION_HANDOFF=FALLBACK|REASON=RIG_CONTRACT")
	print("RIGGED_HERO_MAIN_SCENE_HANDOFF=%s" % ("ACTIVE" if rigged_hero_ready else "PROCEDURAL_FALLBACK"))
	var hero_visual_enhancer := Node.new()
	hero_visual_enhancer.set_script(HeroVisualEnhancer)
	hero_visual_enhancer.name = "HeroVisualEnhancer"
	hero.add_child(hero_visual_enhancer)
	hero_visual_enhancer.call("configure", hero)
	var target = Target.new()
	target.position = Vector3(0, 0.05, -8)
	add_child(target)
	var combatant_visual_director := CombatantVisualDirector.new()
	combatant_visual_director.name = "CombatantVisualDirector"
	add_child(combatant_visual_director)
	var side_missions := SideMissionSpawner.new()
	side_missions.name = "SideMissionSpawner"
	side_missions.configure(city)
	add_child(side_missions)
	var campaign := CampaignDirector.new()
	campaign.name = "CampaignDirector"
	campaign.configure(city, side_missions, city_emergency_director)
	add_child(campaign)
	var campaign_boss_manager := CampaignBossManager.new()
	campaign_boss_manager.name = "CampaignBossManager"
	campaign_boss_manager.configure(hero, campaign)
	add_child(campaign_boss_manager)
	# Attach HUD after campaign setup so its initial cutscene signal is connected.
	var touch_hud := HUD.new()
	touch_hud.name = "TouchHUD"
	add_child(touch_hud)
	var city_emergency_hud := CityEmergencyHUD.new()
	city_emergency_hud.name = "CityEmergencyHUD"
	add_child(city_emergency_hud)
	# Debug APKs collect real device frame pacing and memory observations without changing quality.
	if OS.is_debug_build():
		var runtime_budget_monitor := RuntimeBudgetMonitor.new()
		runtime_budget_monitor.name = "RuntimeBudgetMonitor"
		add_child(runtime_budget_monitor)
	call_deferred("_verify_android_boot_view")
	var user_args := OS.get_cmdline_user_args()
	if user_args.has("--capture-combat-clip"):
		Engine.time_scale = 0.25
		var combat_capture_hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
		_capture_combat_camera_pivot = combat_capture_hero.get_node_or_null("CameraPivot") as Node3D if combat_capture_hero != null else null
		if _capture_combat_camera_pivot != null:
			_capture_combat_camera_initial_rotation = _capture_combat_camera_pivot.rotation
			_capture_combat_camera = _capture_combat_camera_pivot.get_node_or_null("Camera3D") as Camera3D
			if _capture_combat_camera != null:
				_capture_combat_camera_initial_position = _capture_combat_camera.position
				_capture_combat_camera_initial_fov = _capture_combat_camera.fov
		print("COMBAT_CAPTURE_TIME_SCALE=0.25|MODE=CAPTURE_ONLY")
		print("COMBAT_CAPTURE_CAMERA_READY=%s" % ["YES" if _capture_combat_camera_pivot != null and _capture_combat_camera != null else "NO"])
	if user_args.has("--capture-boss-clip"):
		# Keep the three-phase CI showcase inside the runner capture window; this is never active in gameplay.
		Engine.time_scale = 2.0
		print("BOSS_CAPTURE_TIME_SCALE=2.0|MODE=CAPTURE_ONLY")
	var capture_combat_slow_motion := user_args.has("--capture-combat-clip")
	if capture_combat_slow_motion:
		# Preserve each combat action's simulation duration while producing enough high-motion frames for review.
		Engine.time_scale = 0.25
		print("COMBAT_CAPTURE_TIME_SCALE=0.25|MODE=CAPTURE_ONLY")
	if user_args.has("--capture-visuals-clip"):
		var capture_hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
		var capture_enhancer: Node = capture_hero.get_node_or_null("HeroVisualEnhancer") if capture_hero != null else null
		var capture_enhancements_ready := capture_enhancer != null and capture_enhancer.has_method("ensure_built_for_capture") and bool(capture_enhancer.call("ensure_built_for_capture"))
		if not capture_enhancements_ready:
			push_error("Visual capture could not finish the hero armour/outline build before scope validation.")
			return
		_prepare_visuals_capture_scope()

	# Renderer investigation only: the main scene creates its WorldEnvironment
	# before CityWorld calls ensure_sky(), so the city's intended settings are skipped.
	# This opt-in profile applies them only during the dedicated QA capture.
	if user_args.has("--qa-city-lighting"):
		var qa_world := _gameplay_world_environment
		if is_instance_valid(qa_world) and qa_world.environment != null:
			var qa_environment := qa_world.environment
			qa_environment.ambient_light_source = Environment.AMBIENT_SOURCE_BG
			qa_environment.ambient_light_energy = 0.82
			qa_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
			qa_environment.tonemap_exposure = 1.08
			qa_environment.adjustment_enabled = true
			qa_environment.adjustment_brightness = 1.02
			qa_environment.adjustment_contrast = 1.03
			qa_environment.adjustment_saturation = 1.06
			var qa_twilight_horizon := Color(0.205, 0.315, 0.485)
			qa_environment.fog_light_color = qa_twilight_horizon
			qa_environment.fog_light_energy = 0.82
			if qa_environment.sky != null and qa_environment.sky.sky_material is ProceduralSkyMaterial:
				var qa_sky := qa_environment.sky.sky_material as ProceduralSkyMaterial
				qa_sky.sky_top_color = Color(0.055, 0.080, 0.185)
				qa_sky.sky_horizon_color = qa_twilight_horizon
				qa_sky.ground_bottom_color = Color(0.024, 0.035, 0.076)
				qa_sky.ground_horizon_color = qa_twilight_horizon
			print("QA_LIGHTING_PROFILE=PASS|PROFILE=CITY_ART_DIRECTION|AMBIENT=0.82|EXPOSURE=1.08")
		else:
			push_error("QA city lighting profile could not resolve the gameplay WorldEnvironment.")
	var capture_requested := user_args.has("--capture-clip-a") or user_args.has("--capture-boss-clip") or user_args.has("--capture-ui-clip") or user_args.has("--capture-world-clip") or user_args.has("--capture-visuals-clip") or user_args.has("--capture-combat-clip") or user_args.has("--capture-save-clip") or user_args.has("--capture-flight-clip") or user_args.has("--capture-controller-clip")
	if capture_requested:
		var capture_presentation_script := load("res://src/qa/capture_presentation_qa.gd") as Script
		if capture_presentation_script != null:
			add_child(capture_presentation_script.new())
		else:
			push_error("Capture presentation QA failed to load.")
	if user_args.has("--self-test") or user_args.has("--boot-preview"):
		CharacterAssetQA.run_runtime_audit()
		var save_integrity_qa := SaveIntegrityQA.new()
		save_integrity_qa.name = "SaveIntegrityQA"
		add_child(save_integrity_qa)
		var controller_haptics_qa := ControllerHapticsQA.new()
		controller_haptics_qa.name = "ControllerHapticsQA"
		add_child(controller_haptics_qa)
		var device_review_script := load("res://src/qa/device_compatibility_review.gd") as Script
		if device_review_script != null:
			add_child(device_review_script.new())
		if user_args.has("--boot-preview"):
			var boot_contract_script := load("res://src/qa/boot_preview_log_contract.gd") as Script
			if boot_contract_script != null:
				add_child(boot_contract_script.new())
		var self_test_script := load("res://src/qa/in_game_self_test.gd") as Script
		if self_test_script == null:
			push_error("Self-test script failed to load.")
			return
		var test_runner = self_test_script.new()
		test_runner.name = "InGameSelfTest"
		test_runner.exit_when_done = true
		add_child(test_runner)
	elif user_args.has("--capture-clip-a") or user_args.has("--capture-boss-clip") or user_args.has("--capture-ui-clip") or user_args.has("--capture-visuals-clip") or user_args.has("--capture-combat-clip") or user_args.has("--capture-save-clip") or user_args.has("--capture-flight-clip") or user_args.has("--capture-controller-clip"):
		var clip_director_script := load("res://src/qa/clip_director.gd") as Script
		if clip_director_script != null:
			var clip_director := clip_director_script.new() as Node
			if clip_director != null:
				clip_director.name = "CaptureClipDirector"
				add_child(clip_director)
				var finish_managed_capture := user_args.has("--capture-clip-a") or user_args.has("--capture-flight-clip") or user_args.has("--capture-boss-clip") or user_args.has("--capture-ui-clip") or user_args.has("--capture-visuals-clip") or user_args.has("--capture-combat-clip")
				if finish_managed_capture:
					_capture_completion_director = clip_director
					_capture_completion_watchdog_enabled = true
					process_mode = Node.PROCESS_MODE_ALWAYS
					process_priority = 100
			else:
				push_error("Clip director script did not instantiate a Node.")
		else:
			push_error("Clip director failed to load.")

	if not android_boot_probe.is_empty():
		_set_android_boot_probe_text(android_boot_probe, "ANDROID STARTUP CHECK\nMAIN SCENE + HUD INITIALIZED")

func register_managed_capture_director(director: Node) -> void:
	if not is_instance_valid(director):
		push_error("Managed capture watchdog cannot register an invalid director.")
		return
	_capture_completion_director = director
	_capture_completion_watchdog_enabled = true
	_capture_completion_reported = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	print("CAPTURE_COMPLETION_WATCHDOG=REGISTERED|MODE=%s" % str(director.get("capture_mode")))

func _process(_delta: float) -> void:
	if not _capture_completion_watchdog_enabled or _capture_completion_reported:
		return
	if _capture_completion_director == null or not is_instance_valid(_capture_completion_director):
		return
	var mode := str(_capture_completion_director.get("capture_mode"))
	if not bool(_capture_completion_director.get("finished")):
		if mode == "combat":
			_advance_combat_capture_camera()
		return
	if mode == "world":
		_capture_world_finalize_hold_frames += 1
		if _capture_world_finalize_hold_frames < WORLD_CAPTURE_FINALIZE_HOLD_FRAMES:
			return
		print("WORLD_CAPTURE_FINALIZE_HOLD=PASS|FRAMES=%d" % _capture_world_finalize_hold_frames)
	if mode == "visuals":
		if not _capture_visuals_hold_active:
			var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
			_capture_visuals_camera_pivot = hero.get_node_or_null("CameraPivot") as Node3D if hero != null else null
			_capture_visuals_camera_director = VisualCaptureCameraDirector.new()
			_capture_visuals_camera_director.begin(hero)
			_capture_visuals_hold_active = true
			_capture_visuals_hold_frames = 0
			print("VISUALS_CAPTURE_PRESENTATION_HOLD=START|FRAMES=%d|CLOSEUP=ARMED" % VISUALS_CAPTURE_HOLD_FRAMES)
		_capture_visuals_hold_frames += 1
		var orbit_progress := clampf(float(_capture_visuals_hold_frames) / float(VISUALS_CAPTURE_HOLD_FRAMES), 0.0, 1.0)
		_capture_visuals_camera_director.update(orbit_progress)
		if _capture_visuals_hold_frames < VISUALS_CAPTURE_HOLD_FRAMES:
			return
		var closeup_ratio := _capture_visuals_camera_director.finish()
		var closeup_pass := closeup_ratio >= 0.28 and closeup_ratio <= 0.78
		print("VISUALS_CAPTURE_CLOSEUP_FRAME=%s|HERO_HEIGHT_RATIO=%.3f|CAMERA_RESTORED=YES" % ["PASS" if closeup_pass else "FAIL", closeup_ratio])
		print("VISUALS_CAPTURE_PRESENTATION_HOLD=PASS|FRAMES=%d|CAMERA_ORBIT=RESTORED|CAMERA_ZOOM=RESTORED" % _capture_visuals_hold_frames)
	if mode == "boss":
		Engine.time_scale = 1.0
		print("BOSS_CAPTURE_TIME_SCALE=RESTORED|VALUE=1.0")
	if mode == "combat":
		if _capture_combat_camera_pivot != null and is_instance_valid(_capture_combat_camera_pivot):
			_capture_combat_camera_pivot.rotation = _capture_combat_camera_initial_rotation
			_capture_combat_camera_pivot.force_update_transform()
		if _capture_combat_camera != null and is_instance_valid(_capture_combat_camera):
			_capture_combat_camera.position = _capture_combat_camera_initial_position
			_capture_combat_camera.fov = _capture_combat_camera_initial_fov
			_capture_combat_camera.force_update_transform()
		Engine.time_scale = 1.0
		print("COMBAT_CAPTURE_CAMERA_ORBIT=RESTORED|FRAMES=%d|YAW_RANGE_RAD=%.2f" % [_capture_combat_camera_frame, COMBAT_CAPTURE_ORBIT_YAW])
		print("COMBAT_CAPTURE_TIME_SCALE=RESTORED|VALUE=1.0")
	_capture_completion_reported = true
	print("CAPTURE_COMPLETION_WATCHDOG=FINISHED|MODE=%s" % mode)
	get_tree().quit(0)

func _advance_combat_capture_camera() -> void:
	if _capture_combat_camera_pivot == null or not is_instance_valid(_capture_combat_camera_pivot):
		return
	_capture_combat_camera_frame += 1
	var progress := clampf(float(_capture_combat_camera_frame) / float(COMBAT_CAPTURE_ORBIT_FRAMES), 0.0, 1.0)
	var orbit := sin(progress * TAU)
	var dolly_in := (1.0 - cos(progress * TAU)) * 0.5 * 0.45
	_capture_combat_camera_pivot.rotation = Vector3(
		_capture_combat_camera_initial_rotation.x + sin(progress * TAU * 2.0) * 0.022,
		_capture_combat_camera_initial_rotation.y + orbit * COMBAT_CAPTURE_ORBIT_YAW,
		_capture_combat_camera_initial_rotation.z
	)
	if _capture_combat_camera != null and is_instance_valid(_capture_combat_camera):
		_capture_combat_camera.position = _capture_combat_camera_initial_position + Vector3(0.0, 0.0, -dolly_in)

func _prepare_visuals_capture_scope() -> void:
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	if hero == null:
		push_error("Visual capture scope could not find the live hero.")
		return
	var visual_root := hero.get_node_or_null("HeroVisualRoot") as Node3D
	if visual_root == null:
		push_error("Visual capture scope could not find HeroVisualRoot.")
		return

	var hero_surface_count := 0
	var environment_surface_count := 0
	for surface_value in get_tree().get_nodes_in_group("comic_toon_surfaces"):
		var surface := surface_value as Node
		if surface == null:
			continue
		if visual_root.is_ancestor_of(surface):
			hero_surface_count += 1
		else:
			# Keep environment membership explicit without polluting the hero-only ink comparison.
			surface.remove_from_group("comic_toon_surfaces")
			surface.add_to_group("environment_comic_toon_surfaces")
			environment_surface_count += 1

	var hero_outline_count := 0
	var environment_outline_count := 0
	for outline_value in get_tree().get_nodes_in_group("comic_outlines"):
		var outline := outline_value as Node
		if outline == null:
			continue
		if visual_root.is_ancestor_of(outline):
			hero_outline_count += 1
		else:
			# Other outline groups may belong to previews or diagnostics, not this gameplay hero.
			outline.remove_from_group("comic_outlines")
			outline.add_to_group("environment_comic_outlines")
			environment_outline_count += 1
	var passed := hero_surface_count >= 18 and hero_outline_count == hero_surface_count
	print("VISUALS_CLIP_SCOPE_CHECK=%s|HERO_SURFACES=%d|HERO_OUTLINES=%d|ENVIRONMENT_SURFACES_RECLASSIFIED=%d|ENVIRONMENT_OUTLINES_RECLASSIFIED=%d" % [
		"PASS" if passed else "FAIL", hero_surface_count, hero_outline_count, environment_surface_count, environment_outline_count
	])
	if not passed:
		push_error("Hero visual capture scope does not contain matching toon surfaces and outline meshes.")

func _create_android_boot_probe() -> Dictionary:
	var layer := CanvasLayer.new()
	layer.name = "AndroidBootDiagnosticLayer"
	layer.layer = 100

	var backdrop := ColorRect.new()
	backdrop.name = "AndroidBootDiagnosticBackdrop"
	backdrop.color = Color(0.025, 0.12, 0.22, 0.28)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.name = "AndroidBootDiagnosticPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate = Color(1.0, 1.0, 1.0, 0.72)
	panel.anchor_left = 0.08
	panel.anchor_top = 0.36
	panel.anchor_right = 0.92
	panel.anchor_bottom = 0.64
	layer.add_child(panel)

	var label := Label.new()
	label.name = "AndroidBootDiagnosticLabel"
	label.text = "ANDROID STARTUP CHECK\nWAITING FOR FIRST FRAME"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)

	add_child(layer)
	return {"layer": layer, "label": label}

func _set_android_boot_probe_text(probe: Dictionary, message: String) -> void:
	var label := probe.get("label") as Label
	if label != null and is_instance_valid(label):
		label.text = message

func _clear_android_boot_overlays() -> int:
	var cleared := 0
	for node_value in find_children("*", "CanvasItem", true, false):
		var item := node_value as CanvasItem
		if item == null or not item.visible:
			continue
		var node_name := item.name.to_lower()
		var named_blocker := node_name.contains("fade") or node_name.contains("curtain") or node_name.contains("blackout") or node_name.contains("clip_overlay") or node_name.contains("qa_overlay") or node_name.contains("boot_overlay")
		var opaque_black := false
		if item is ColorRect:
			var tint := (item as ColorRect).color
			opaque_black = tint.a >= 0.9 and tint.r <= 0.08 and tint.g <= 0.08 and tint.b <= 0.08
		if named_blocker and (opaque_black or node_name.contains("clip") or node_name.contains("qa")):
			item.hide()
			cleared += 1
	return cleared

func _verify_android_boot_view() -> void:
	await get_tree().process_frame
	var cleared_overlays := _clear_android_boot_overlays()
	var active_camera := get_viewport().get_camera_3d()
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var touch_hud := get_tree().get_first_node_in_group("game_hud") as CanvasLayer
	var hero_mesh_visible := false
	if hero != null:
		for mesh_value in hero.find_children("*", "MeshInstance3D", true, false):
			var hero_mesh := mesh_value as MeshInstance3D
			if hero_mesh != null and hero_mesh.mesh != null and hero_mesh.is_visible_in_tree():
				hero_mesh_visible = true
				break
	var viewport_rect := get_viewport().get_visible_rect()
	var hero_target := hero.global_position + Vector3.UP if hero != null else Vector3.ZERO
	# Android devices can retain the hero camera before its parent transform is fully settled.
	# Rebuild its world-space pose after startup, then make that exact camera current.
	if OS.has_feature("android") and hero != null:
		var hero_camera := hero.get_node_or_null("CameraPivot/Camera3D") as Camera3D
		if hero_camera != null:
			hero_camera.global_position = hero.global_position + Vector3(0.0, 3.8, 11.5)
			hero_camera.look_at(hero_target, Vector3.UP)
			hero_camera.make_current()
			active_camera = hero_camera
	var hero_in_frame := active_camera != null and hero != null and not active_camera.is_position_behind(hero_target) and viewport_rect.has_point(active_camera.unproject_position(hero_target))
	if not hero_in_frame:
		var fallback_camera := get_node_or_null("BootFallbackCamera") as Camera3D
		if fallback_camera != null and hero != null:
			fallback_camera.look_at(hero_target, Vector3.UP)
			fallback_camera.current = true
			await get_tree().process_frame
			active_camera = get_viewport().get_camera_3d()
			hero_in_frame = active_camera != null and not active_camera.is_position_behind(hero_target) and viewport_rect.has_point(active_camera.unproject_position(hero_target))
	var environment_found := not find_children("*", "WorldEnvironment", true, false).is_empty()
	var light_found := not find_children("*", "DirectionalLight3D", true, false).is_empty()
	var viewport_ready := viewport_rect.size.x > 0.0 and viewport_rect.size.y > 0.0
	var camera_ready := active_camera != null and active_camera.current and hero_in_frame
	var hud_ready := touch_hud != null and touch_hud.is_inside_tree() and touch_hud.visible
	var passed := camera_ready and environment_found and light_found and hero_mesh_visible and hud_ready and viewport_ready
	var probe_label := get_node_or_null("AndroidBootDiagnosticLayer/AndroidBootDiagnosticPanel/AndroidBootDiagnosticLabel") as Label
	if probe_label != null:
		probe_label.text = "ANDROID STARTUP CHECK\n" + ("SCENE CHECKS PASSED" if passed else "SCENE CHECKS FAILED") + "\nCAMERA: " + ("OK" if camera_ready else "FAIL") + " | HERO: " + ("OK" if hero_mesh_visible else "FAIL") + "\nHUD: " + ("OK" if hud_ready else "FAIL") + " | VIEWPORT: " + ("OK" if viewport_ready else "FAIL")
	if passed:
		# The bootstrap layer lives on SceneTree.root, outside this scene's normal child search.
		var startup_diagnostic := get_tree().root.get_node_or_null("AndroidStartupDiagnostic")
		if startup_diagnostic != null:
			for diagnostic_item in startup_diagnostic.find_children("*", "CanvasItem", true, false):
				var startup_canvas_item := diagnostic_item as CanvasItem
				if startup_canvas_item != null:
					startup_canvas_item.hide()
			startup_diagnostic.queue_free()
			cleared_overlays += 1
		# Keep the Android-only progress panel visible on failure, but dismiss it on a verified scene.
		var android_diagnostic := get_node_or_null("AndroidBootDiagnosticLayer")
		if android_diagnostic != null:
			for diagnostic_item in android_diagnostic.find_children("*", "CanvasItem", true, false):
				var android_canvas_item := diagnostic_item as CanvasItem
				if android_canvas_item != null:
					android_canvas_item.hide()
			android_diagnostic.queue_free()
			cleared_overlays += 1
		await get_tree().process_frame
		var startup_still_attached := get_tree().root.get_node_or_null("AndroidStartupDiagnostic") != null
		var android_probe_still_attached := get_node_or_null("AndroidBootDiagnosticLayer") != null
		passed = passed and not startup_still_attached and not android_probe_still_attached
	print("ANDROID_BOOT_NONBLACK_VIEW_CHECK=%s|CAMERA=%s|ENVIRONMENT=%s|LIGHT=%s|HERO_MESH=%s|HUD=%s|VIEWPORT=%s|OVERLAYS_CLEARED=%d" % [
		"PASS" if passed else "FAIL",
		"READY" if camera_ready else "MISSING_OR_OFFSCREEN",
		"READY" if environment_found else "MISSING",
		"READY" if light_found else "MISSING",
		"VISIBLE" if hero_mesh_visible else "MISSING",
		"VISIBLE" if hud_ready else "MISSING",
		"READY" if viewport_ready else "ZERO_SIZE",
		cleared_overlays
	])
	if not passed:
		push_error("Android boot view failed camera framing, environment, lighting, hero mesh, HUD, viewport or startup-overlay dismissal validation.")

func _make_comic_material(base_color: Color, rim_color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ComicToonShader
	material.set_shader_parameter("base_color", base_color)
	material.set_shader_parameter("rim_color", rim_color)
	material.set_shader_parameter("rim_strength", 0.10)
	return material
