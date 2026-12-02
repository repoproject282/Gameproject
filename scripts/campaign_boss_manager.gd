extends Node3D
## Campaign-gated finale boss lifecycle and checkpointed phase story beats.

const BossTarget = preload("res://scripts/training_target.gd")
const CampaignClipQA = preload("res://src/qa/campaign_clip_qa.gd")
const BossArenaDirector = preload("res://scripts/boss_arena_visual_director.gd")
const PHASE_TITLES: Array[String] = [
	"",
	"OPENING ASSAULT",
	"ESCALATION",
	"FINAL DESPERATION"
]
const PHASE_TWO_RESUME_HEALTH_RATIO := 0.64
const PHASE_THREE_RESUME_HEALTH_RATIO := 0.29

signal encounter_started(boss: CharacterBody3D)
signal phase_transitioned(phase: int, title: String)
signal clip_review_handoff(report: Dictionary)
signal encounter_completed

var _hero: Node3D
var _campaign: Node
var _boss: CharacterBody3D
var _arena_director: Node3D
var _encounter_active := false
var _encounter_completed := false
var _current_phase := 0
var phase_transition_count := 0
var _last_clip_review_handoff: Dictionary = {}

var _capture_boss_clip := false
var _capture_boss_camera_pivot: Node3D
var _capture_boss_camera_original_rotation := Vector3.ZERO
var _capture_boss_camera_rotation_saved := false

func _process(_delta: float) -> void:
	if not _capture_boss_clip or not _encounter_active or _boss == null or not is_instance_valid(_boss):
		return
	if float(_boss.get("telegraph_timer")) <= 0.0:
		return
	# Capture-only staging: keep the final attack ring anchored while the safe-frame proof is recorded.
	_boss.velocity.x = 0.0
	_boss.velocity.z = 0.0
	var inner_warning := _boss.get("telegraph_ring") as MeshInstance3D
	var outer_warning := _boss.get("boss_telegraph_outer") as MeshInstance3D
	if inner_warning != null:
		inner_warning.visible = true
	if outer_warning != null:
		outer_warning.visible = true

func configure(hero: Node3D, campaign: Node) -> void:
	_hero = hero
	_campaign = campaign

func _ready() -> void:
	add_to_group("campaign_boss_manager")
	if _campaign == null or not is_instance_valid(_campaign):
		_campaign = get_tree().get_first_node_in_group("campaign_director")
	if _campaign != null and _campaign.has_signal("finale_unlocked"):
		var unlock_callback := Callable(self, "_on_finale_unlocked")
		if not _campaign.is_connected("finale_unlocked", unlock_callback):
			_campaign.connect("finale_unlocked", unlock_callback)
	if _campaign != null and _campaign.has_method("is_finale_unlocked") and _campaign.has_method("is_boss_defeated"):
		if bool(_campaign.call("is_finale_unlocked")) and not bool(_campaign.call("is_boss_defeated")):
			call_deferred("_on_finale_unlocked")

func _on_finale_unlocked() -> void:
	start_encounter()

func _get_saved_checkpoint_phase() -> int:
	if _campaign == null or not is_instance_valid(_campaign) or not _campaign.has_method("get_save_data"):
		return 0
	var saved_data: Variant = _campaign.call("get_save_data")
	if typeof(saved_data) != TYPE_DICTIONARY:
		return 0
	return clampi(int(saved_data.get("boss_phase_checkpoint", 0)), 0, 3)

func start_encounter(force_for_qa: bool = false) -> bool:
	if _encounter_active or _encounter_completed or _hero == null or not is_instance_valid(_hero):
		return false
	if _campaign == null or not is_instance_valid(_campaign):
		return false
	if not force_for_qa:
		if not _campaign.has_method("is_finale_unlocked") or not bool(_campaign.call("is_finale_unlocked")):
			return false
		if _campaign.has_method("is_boss_defeated") and bool(_campaign.call("is_boss_defeated")):
			return false

	_capture_boss_clip = force_for_qa and OS.get_cmdline_user_args().has("--capture-boss-clip")
	_capture_boss_camera_pivot = null
	_capture_boss_camera_rotation_saved = false
	if _capture_boss_clip:
		_capture_boss_camera_pivot = _hero.get_node_or_null("CameraPivot") as Node3D
		if _capture_boss_camera_pivot != null:
			_capture_boss_camera_original_rotation = _capture_boss_camera_pivot.rotation
			_capture_boss_camera_rotation_saved = true
	var boss := BossTarget.new() as CharacterBody3D
	if boss == null:
		return false
	boss.call("configure_archetype", "boss")
	boss.set("defeated_removes_target", true)
	var starting_phase := _get_saved_checkpoint_phase()
	var resume_health_ratio := 1.0
	if starting_phase == 2:
		resume_health_ratio = PHASE_TWO_RESUME_HEALTH_RATIO
	elif starting_phase == 3:
		resume_health_ratio = PHASE_THREE_RESUME_HEALTH_RATIO
	var boss_max_health := float(boss.get("max_health"))
	if boss_max_health <= 0.0:
		boss.free()
		return false
	boss.set("health", boss_max_health * resume_health_ratio)
	boss.name = "CampaignFinalBoss"
	add_child(boss)
	# TorusMesh warnings are authored in local XY; rotate both into the arena floor XZ plane.
	var inner_attack_warning := boss.get("telegraph_ring") as MeshInstance3D
	var outer_attack_warning := boss.get("boss_telegraph_outer") as MeshInstance3D
	if inner_attack_warning != null:
		inner_attack_warning.rotation_degrees.x = 90.0
	if outer_attack_warning != null:
		outer_attack_warning.rotation_degrees.x = 90.0
	boss.global_position = _hero.global_position + Vector3(0.0, 0.0, -10.0)
	if boss.has_signal("boss_phase_changed"):
		boss.connect("boss_phase_changed", Callable(self, "_on_boss_phase_changed"))
	if boss.has_signal("boss_defeated"):
		boss.connect("boss_defeated", Callable(self, "_on_boss_defeated"))

	_boss = boss
	if _arena_director != null and is_instance_valid(_arena_director):
		_arena_director.queue_free()
	_arena_director = BossArenaDirector.new() as Node3D
	_arena_director.name = "BossArenaVisualDirector"
	add_child(_arena_director)
	_arena_director.call("configure", _hero.global_position)
	_encounter_active = true
	_encounter_completed = false
	_current_phase = maxi(starting_phase, 1)
	_arena_director.call("set_phase", _current_phase)
	phase_transition_count = 0
	_last_clip_review_handoff.clear()
	if _campaign.has_method("record_boss_phase_checkpoint"):
		_campaign.call("record_boss_phase_checkpoint", _current_phase)
	encounter_started.emit(boss)
	return true

func _on_boss_phase_changed(phase: int, previous_phase: int) -> void:
	if not _encounter_active or phase <= _current_phase or phase < 1 or phase > 3:
		return
	_current_phase = phase
	if _arena_director != null and is_instance_valid(_arena_director):
		_arena_director.call("set_phase", phase)
	if _boss != null and is_instance_valid(_boss) and _hero != null and is_instance_valid(_hero):
		var phase_offset := Vector3(0.0, 0.0, -10.0)
		if phase == 2:
			phase_offset = Vector3(8.0, 0.0, -8.0)
		elif phase == 3:
			# Give the final approach enough runway so the warning radius remains in front of the player camera.
			phase_offset = Vector3(-6.0, 0.0, -16.0)
		_boss.global_position = _hero.global_position + phase_offset
		_boss.velocity = Vector3.ZERO
		if phase == 3 and _capture_boss_clip:
			# Hold the final boss at the staged range and aim the QA camera at the warning zone.
			_boss.set_physics_process(false)
			if _capture_boss_camera_pivot != null and is_instance_valid(_capture_boss_camera_pivot):
				var local_boss_direction := _hero.to_local(_boss.global_position)
				_capture_boss_camera_pivot.rotation.y = atan2(-local_boss_direction.x, -local_boss_direction.z)
				_capture_boss_camera_pivot.force_update_transform()
				var active_camera := get_viewport().get_camera_3d()
				if active_camera != null:
					active_camera.force_update_transform()
					var viewport_rect := get_viewport().get_visible_rect()
					var safe_rect := Rect2(viewport_rect.position + viewport_rect.size * 0.06, viewport_rect.size * 0.88)
					var boss_focus := _boss.global_position + Vector3.UP
					var hero_focus := _hero.global_position + Vector3.UP
					var boss_screen := active_camera.unproject_position(boss_focus)
					var hero_screen := active_camera.unproject_position(hero_focus)
					print("BOSS_CAPTURE_CAMERA_STAGE=PHASE3|BOSS_SCREEN=(%.1f,%.1f)|HERO_SCREEN=(%.1f,%.1f)|BOSS_BEHIND=%s|HERO_BEHIND=%s|BOSS_SAFE=%s|HERO_SAFE=%s" % [boss_screen.x, boss_screen.y, hero_screen.x, hero_screen.y, str(active_camera.is_position_behind(boss_focus)), str(active_camera.is_position_behind(hero_focus)), str(safe_rect.has_point(boss_screen)), str(safe_rect.has_point(hero_screen))])
		_spawn_phase_transition_burst(phase, _boss.global_position)
	if _campaign != null and is_instance_valid(_campaign) and _campaign.has_method("record_boss_phase_checkpoint"):
		_campaign.call("record_boss_phase_checkpoint", phase)
	phase_transitioned.emit(phase, PHASE_TITLES[phase])
	var report: Dictionary = {}
	if phase == 2:
		report = CampaignClipQA.build_phase_two_handoff(self, get_tree().current_scene)
	elif phase == 3:
		report = CampaignClipQA.build_phase_three_handoff(self, _campaign, _hero)
	_last_clip_review_handoff = report.duplicate(true)
	clip_review_handoff.emit(_last_clip_review_handoff.duplicate(true))
	assert(bool(_last_clip_review_handoff.get("passed", false)), "Campaign phase visual QA handoff failed for phase %d." % phase)

func _spawn_phase_transition_burst(phase: int, world_position: Vector3) -> void:
	if phase < 2 or phase > 3:
		return
	var burst := MeshInstance3D.new()
	burst.name = "BossPhaseTransitionBurst"
	burst.add_to_group("boss_phase_transition_fx")
	burst.set_meta("boss_phase", phase)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.15
	ring_mesh.outer_radius = 1.34
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 8
	burst.mesh = ring_mesh
	burst.rotation_degrees.x = 90.0
	burst.scale = Vector3.ONE * 0.35
	var burst_material := StandardMaterial3D.new()
	burst_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	burst_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var burst_color := Color(1.0, 0.50, 0.10, 0.9) if phase == 2 else Color(1.0, 0.12, 0.035, 0.95)
	burst_material.albedo_color = burst_color
	burst_material.emission_enabled = true
	burst_material.emission = burst_color
	burst_material.emission_energy_multiplier = 2.0
	burst.material_override = burst_material
	add_child(burst)
	burst.global_position = world_position + Vector3.UP * 0.12
	phase_transition_count += 1
	var tween: Tween = burst.create_tween()
	tween.set_parallel(true)
	tween.tween_property(burst, "scale", Vector3.ONE * 3.2, 0.52)
	tween.tween_property(burst_material, "albedo_color:a", 0.0, 0.52)
	tween.chain().tween_callback(Callable(burst, "queue_free"))
	_spawn_phase_transition_core(phase, world_position, burst_color)

func _spawn_phase_transition_core(phase: int, world_position: Vector3, core_color: Color) -> void:
	var core := MeshInstance3D.new()
	core.name = "BossPhaseTransitionCore"
	core.add_to_group("boss_phase_transition_core")
	core.set_meta("boss_phase", phase)
	var sphere := SphereMesh.new()
	sphere.radius = 0.34
	sphere.height = 0.68
	sphere.radial_segments = 16
	sphere.rings = 8
	core.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = core_color
	material.emission_enabled = true
	material.emission = core_color
	material.emission_energy_multiplier = 3.5
	core.material_override = material
	add_child(core)
	core.global_position = world_position + Vector3.UP * 0.12
	core.scale = Vector3.ONE * 0.18
	var core_tween: Tween = core.create_tween()
	core_tween.set_parallel(true)
	core_tween.tween_property(core, "scale", Vector3.ONE * 1.45, 0.36)
	core_tween.tween_property(material, "albedo_color:a", 0.0, 0.36)
	core_tween.chain().tween_callback(Callable(core, "queue_free"))

func get_phase_transition_count() -> int:
	return phase_transition_count

func get_last_clip_review_handoff() -> Dictionary:
	return _last_clip_review_handoff.duplicate(true)

func _on_boss_defeated() -> void:
	if not _encounter_active:
		return
	_encounter_active = false
	_encounter_completed = true
	if _arena_director != null and is_instance_valid(_arena_director):
		_arena_director.call("play_victory_clear")
	if _campaign != null and is_instance_valid(_campaign) and _campaign.has_method("record_boss_defeated"):
		_campaign.call("record_boss_defeated")
	encounter_completed.emit()

func get_boss() -> CharacterBody3D:
	return _boss if _boss != null and is_instance_valid(_boss) else null

func get_current_phase() -> int:
	return _current_phase

func get_phase_title() -> String:
	return PHASE_TITLES[_current_phase] if _current_phase >= 1 and _current_phase < PHASE_TITLES.size() else "NO ACTIVE PHASE"

func is_encounter_active() -> bool:
	return _encounter_active

func is_encounter_completed() -> bool:
	return _encounter_completed

func abort_encounter() -> void:
	if _capture_boss_camera_rotation_saved and _capture_boss_camera_pivot != null and is_instance_valid(_capture_boss_camera_pivot):
		_capture_boss_camera_pivot.rotation = _capture_boss_camera_original_rotation
		_capture_boss_camera_pivot.force_update_transform()
	_capture_boss_camera_pivot = null
	_capture_boss_camera_rotation_saved = false
	if _boss != null and is_instance_valid(_boss) and not _boss.is_queued_for_deletion():
		_boss.queue_free()
	_boss = null
	if _arena_director != null and is_instance_valid(_arena_director):
		_arena_director.queue_free()
	_arena_director = null
	_encounter_active = false
	_encounter_completed = false
	_capture_boss_clip = false
	_current_phase = 0
	_last_clip_review_handoff.clear()
