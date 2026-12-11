extends RefCounted
## Deterministic campaign phase-transition review handoff.

static func build_phase_two_handoff(manager: Node, _scene_root: Node) -> Dictionary:
	if manager == null or not is_instance_valid(manager):
		return {"topic": "campaign_boss_phase_transition", "frames": [], "passed": false}
	var phase := int(manager.call("get_current_phase")) if manager.has_method("get_current_phase") else 0
	var transition_count := int(manager.call("get_phase_transition_count")) if manager.has_method("get_phase_transition_count") else 0
	var burst_count := _count_phase_bursts(manager, 2)
	var core_count := _count_phase_cores(manager, 2)
	var core_visual_valid := _phase_core_visual_valid(manager, 2)
	var boss := manager.call("get_boss") as CharacterBody3D if manager.has_method("get_boss") else null
	var phase_two_attack_profile_valid := boss != null and is_equal_approx(float(boss.get("boss_lunge_speed")), 8.8) and is_equal_approx(float(boss.get("boss_lunge_duration")), 0.21) and _boss_telegraph_planes_valid(boss)
	var passed := phase == 2 and transition_count == 1 and burst_count == 1 and core_count == 1 and core_visual_valid and phase_two_attack_profile_valid
	return {
		"topic": "campaign_boss_phase_transition",
		"frames": [
			{"id": "CAMPAIGN_P2_01_CHECKPOINT", "passed": phase == 2},
			{"id": "CAMPAIGN_P2_02_SHOCK_RING", "passed": burst_count == 1},
			{"id": "CAMPAIGN_P2_03_EMISSIVE_CORE", "passed": core_count == 1 and core_visual_valid},
			{"id": "CAMPAIGN_P2_04_ATTACK_ESCALATION", "passed": phase_two_attack_profile_valid},
			{"id": "CAMPAIGN_P2_05_DUPLICATE_GUARD", "passed": transition_count == 1}
		],
		"passed": passed
	}

static func build_phase_three_handoff(manager: Node, campaign: Node, hero: Node3D) -> Dictionary:
	if manager == null or not is_instance_valid(manager) or campaign == null or not is_instance_valid(campaign) or hero == null or not is_instance_valid(hero):
		return {"topic": "campaign_boss_phase_three", "frames": [], "passed": false}
	var phase := int(manager.call("get_current_phase")) if manager.has_method("get_current_phase") else 0
	var transition_count := int(manager.call("get_phase_transition_count")) if manager.has_method("get_phase_transition_count") else 0
	var saved: Dictionary = campaign.call("get_save_data") if campaign.has_method("get_save_data") else {}
	var checkpoint_ok := int(saved.get("boss_phase_checkpoint", 0)) == 3
	var burst_count := _count_phase_bursts(manager, 3)
	var core_count := _count_phase_cores(manager, 3)
	var core_visual_valid := _phase_core_visual_valid(manager, 3)
	var boss := manager.call("get_boss") as CharacterBody3D if manager.has_method("get_boss") else null
	var boss_position_ok := boss != null and boss.global_position.is_equal_approx(hero.global_position + Vector3(-6.0, 0.0, -16.0))
	var title_ok := manager.has_method("get_phase_title") and str(manager.call("get_phase_title")) == "FINAL DESPERATION"
	var phase_three_attack_profile_valid := boss != null and is_equal_approx(float(boss.get("boss_lunge_speed")), 10.4) and is_equal_approx(float(boss.get("boss_lunge_duration")), 0.24) and _boss_telegraph_planes_valid(boss)
	var frames: Array[Dictionary] = [
		{"id": "CAMPAIGN_P3_01_CHECKPOINT", "passed": phase == 3 and checkpoint_ok},
		{"id": "CAMPAIGN_P3_02_SHOCK_RING", "passed": burst_count == 1},
		{"id": "CAMPAIGN_P3_03_EMISSIVE_CORE", "passed": core_count == 1 and core_visual_valid},
		{"id": "CAMPAIGN_P3_04_BOSS_REPOSITION", "passed": boss_position_ok},
		{"id": "CAMPAIGN_P3_05_FINAL_DESPERATION_TITLE", "passed": title_ok},
		{"id": "CAMPAIGN_P3_06_ATTACK_ESCALATION", "passed": phase_three_attack_profile_valid},
		{"id": "CAMPAIGN_P3_07_DUPLICATE_STALE_EVENT_GUARD", "passed": transition_count == 2}
	]
	var passed := true
	for frame in frames:
		passed = passed and bool(frame.get("passed", false))
	return {"topic": "campaign_boss_phase_three", "frames": frames, "passed": passed}

static func _count_phase_bursts(manager: Node, phase: int) -> int:
	var count := 0
	for child in manager.get_children():
		if child.is_in_group("boss_phase_transition_fx") and int(child.get_meta("boss_phase", -1)) == phase and not child.is_queued_for_deletion():
			count += 1
	return count

static func _count_phase_cores(manager: Node, phase: int) -> int:
	var count := 0
	for child in manager.get_children():
		if child is MeshInstance3D and child.is_in_group("boss_phase_transition_core") and int(child.get_meta("boss_phase", -1)) == phase and not child.is_queued_for_deletion():
			count += 1
	return count

static func _phase_core_visual_valid(manager: Node, phase: int) -> bool:
	var boss := manager.call("get_boss") as CharacterBody3D if manager.has_method("get_boss") else null
	if boss == null:
		return false
	var expected_color := Color(1.0, 0.50, 0.10, 0.9) if phase == 2 else Color(1.0, 0.12, 0.035, 0.95)
	var expected_position := boss.global_position + Vector3.UP * 0.12
	for child in manager.get_children():
		if not child is MeshInstance3D or not child.is_in_group("boss_phase_transition_core"):
			continue
		if int(child.get_meta("boss_phase", -1)) != phase:
			continue
		var core := child as MeshInstance3D
		var sphere := core.mesh as SphereMesh
		var material := core.material_override as StandardMaterial3D
		if sphere == null or sphere.radius < 0.3 or material == null:
			continue
		if not material.emission_enabled or not material.emission.is_equal_approx(expected_color):
			continue
		if not core.global_position.is_equal_approx(expected_position):
			continue
		return true
	return false


static func _boss_telegraph_planes_valid(boss: CharacterBody3D) -> bool:
	if boss == null or not is_instance_valid(boss):
		return false
	var inner_warning := boss.get("telegraph_ring") as MeshInstance3D
	var outer_warning := boss.get("boss_telegraph_outer") as MeshInstance3D
	return inner_warning != null and outer_warning != null \
		and is_equal_approx(inner_warning.rotation_degrees.x, 90.0) \
		and is_equal_approx(outer_warning.rotation_degrees.x, 90.0)
