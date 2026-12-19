extends SceneTree
## Regression checks for campaign regional-visit validation and milestone gating.
const CampaignDirector = preload("res://scripts/campaign_director.gd")
const CampaignBossManager = preload("res://scripts/campaign_boss_manager.gd")
const CampaignClipQA = preload("res://src/qa/campaign_clip_qa.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: int = 0
	failures += _check_saved_destination_filter()
	failures += _check_non_array_payload()
	failures += _check_live_arrival_validation()
	failures += _check_two_region_milestone()
	failures += _check_duplicate_arrivals_and_milestone_once()
	failures += _check_boss_defeat_is_terminal()
	failures += _check_boss_checkpoint_resume()
	failures += _check_phase_transition_checkpoint_and_visual()
	failures += _check_phase_three_transition_and_stale_guard()
	if failures == 0:
		print("CAMPAIGN_DESTINATION_QA: PASS (9 regression checks + phase-two and phase-three clip handoffs)")
	else:
		push_error("CAMPAIGN_DESTINATION_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_saved_destination_filter() -> int:
	var saved := CampaignDirector.sanitize_visited_destination_ids(["unknown_city", "london", "london", "meridian", "tokyo", ""])
	return _expect(saved == ["london", "tokyo"], "Saved visited destinations must keep only unique supported regions.")

func _check_non_array_payload() -> int:
	var saved := CampaignDirector.sanitize_visited_destination_ids({"london": true})
	return _expect(saved.is_empty(), "Malformed destination payloads must restore as an empty list.")

func _check_live_arrival_validation() -> int:
	var campaign := CampaignDirector.new()
	campaign.set_save_persistence_enabled(false)
	campaign._on_destination_arrived({"id":"unknown_city", "name":"Unknown"})
	var saved: Dictionary = campaign.get_save_data()
	var visited: Array = saved.get("visited_destinations", [])
	var passed: bool = visited.is_empty() and not bool(saved.get("global_deployment_milestone_queued", false))
	campaign.free()
	return _expect(passed, "Unknown live arrival events must not count as campaign discoveries.")

func _check_two_region_milestone() -> int:
	var campaign := CampaignDirector.new()
	campaign.set_save_persistence_enabled(false)
	campaign._on_destination_arrived({"id":"london", "name":"Thames Vector"})
	var first_save: Dictionary = campaign.get_save_data()
	var first_visited: Array = first_save.get("visited_destinations", [])
	var first_locked: bool = not bool(first_save.get("global_deployment_milestone_queued", false))
	campaign._on_destination_arrived({"id":"tokyo", "name":"Neon Ward"})
	var second_save: Dictionary = campaign.get_save_data()
	var second_visited: Array = second_save.get("visited_destinations", [])
	var milestone_queued: bool = bool(second_save.get("global_deployment_milestone_queued", false))
	var milestone_found := false
	for cutscene in second_save.get("queued_cutscenes", []):
		if str(cutscene.get("id", "")) == "global_deployment_milestone":
			milestone_found = true
	var passed: bool = first_visited.size() == 1 and first_locked and second_visited.size() == 2 and milestone_queued and milestone_found
	campaign.free()
	return _expect(passed, "Exactly two distinct valid regions should queue the global deployment milestone.")

func _check_duplicate_arrivals_and_milestone_once() -> int:
	var campaign := CampaignDirector.new()
	campaign.set_save_persistence_enabled(false)
	campaign._on_destination_arrived({"id":"london", "name":"Thames Vector"})
	campaign._on_destination_arrived({"id":"london", "name":"Duplicate Thames"})
	campaign._on_destination_arrived({"id":"tokyo", "name":"Neon Ward"})
	campaign._on_destination_arrived({"id":"paris", "name":"Seine Signal"})
	var saved: Dictionary = campaign.get_save_data()
	var visited: Array = saved.get("visited_destinations", [])
	var queued: Array = saved.get("queued_cutscenes", [])
	var milestone_count := 0
	var duplicate_arrival_count := 0
	for cutscene_value in queued:
		if not cutscene_value is Dictionary:
			continue
		var cutscene_id := str(cutscene_value.get("id", ""))
		if cutscene_id == "global_deployment_milestone":
			milestone_count += 1
		if cutscene_id == "arrival_london":
			duplicate_arrival_count += 1
	var passed: bool = visited == ["london", "tokyo", "paris"]
	passed = passed and milestone_count == 1 and duplicate_arrival_count == 0
	campaign.free()
	return _expect(passed, "Repeated region arrivals must not duplicate briefings or re-queue the global milestone.")

func _check_boss_defeat_is_terminal() -> int:
	var campaign := CampaignDirector.new()
	campaign.set_save_persistence_enabled(false)
	campaign.record_boss_phase_checkpoint(2)
	campaign.record_boss_defeated()
	campaign.record_boss_phase_checkpoint(3)
	campaign.record_boss_defeated()
	var saved: Dictionary = campaign.get_save_data()
	var pending: Dictionary = campaign.get_pending_cutscene()
	var passed := bool(saved.get("boss_defeated", false))
	passed = passed and int(saved.get("boss_phase_checkpoint", 0)) == 2
	passed = passed and str(pending.get("id", "")) == "campaign_boss_phase_2"
	var defeated_briefing_count := 0
	for queued_value in saved.get("queued_cutscenes", []):
		if queued_value is Dictionary and str(queued_value.get("id", "")) == "campaign_boss_defeated":
			defeated_briefing_count += 1
	passed = passed and defeated_briefing_count == 1
	campaign.free()
	return _expect(passed, "Boss defeat must be terminal, preserve its final checkpoint, and queue one completion briefing.")

func _check_boss_checkpoint_resume() -> int:
	var failures := 0
	var root_node := Node3D.new()
	get_root().add_child(root_node)
	var hero := CharacterBody3D.new()
	root_node.add_child(hero)
	for checkpoint in [1, 2, 3]:
		var campaign := CampaignDirector.new()
		campaign.set_save_persistence_enabled(false)
		campaign.load_save_data({"boss_phase_checkpoint": checkpoint})
		var manager := CampaignBossManager.new()
		manager.configure(hero, campaign)
		root_node.add_child(manager)
		var started: bool = manager.start_encounter(true)
		var boss: CharacterBody3D = manager.get_boss()
		var expected_ratio := 1.0
		if checkpoint == 2:
			expected_ratio = 0.64
		elif checkpoint == 3:
			expected_ratio = 0.29
		var actual_ratio := float(boss.get("health")) / maxf(1.0, float(boss.get("max_health"))) if boss != null else 0.0
		var passed := started and manager.get_current_phase() == checkpoint and is_equal_approx(actual_ratio, expected_ratio)
		failures += _expect(passed, "Boss checkpoint %d must resume at its matching phase and health ratio." % checkpoint)
		manager.abort_encounter()
		manager.queue_free()
		campaign.free()
	root_node.queue_free()
	return failures

func _check_phase_transition_checkpoint_and_visual() -> int:
	var root_node := Node3D.new()
	get_root().add_child(root_node)
	var hero := CharacterBody3D.new()
	root_node.add_child(hero)
	var campaign := CampaignDirector.new()
	campaign.set_save_persistence_enabled(false)
	var manager := CampaignBossManager.new()
	manager.configure(hero, campaign)
	root_node.add_child(manager)
	var started := manager.start_encounter(true)
	var boss := manager.get_boss()
	if boss == null or not boss.has_signal("boss_phase_changed"):
		manager.abort_encounter()
		root_node.queue_free()
		campaign.free()
		return _expect(false, "Boss must expose phase-transition signal for QA.")
	boss.emit_signal("boss_phase_changed", 2, 1)
	boss.emit_signal("boss_phase_changed", 2, 1)
	var saved: Dictionary = campaign.get_save_data()
	var checkpoint_ok := manager.get_current_phase() == 2 and int(saved.get("boss_phase_checkpoint", 0)) == 2
	var burst_ok := manager.get_phase_transition_count() == 1 and not root_node.get_tree().get_nodes_in_group("boss_phase_transition_fx").is_empty()
	var cutscene_ok := str(campaign.get_pending_cutscene().get("id", "")) == "campaign_boss_phase_2"
	var handoff := CampaignClipQA.build_phase_two_handoff(manager, root_node)
	var frame_count := 0
	for frame in handoff.get("frames", []):
		if bool(frame.get("passed", false)):
			frame_count += 1
	var passed := started and checkpoint_ok and burst_ok and cutscene_ok and bool(handoff.get("passed", false)) and frame_count == 3
	print("CAMPAIGN_CLIP_HANDOFF: ", handoff)
	manager.abort_encounter()
	root_node.queue_free()
	campaign.free()
	return _expect(passed, "Phase transition must checkpoint, create one burst, queue briefing and pass all three deterministic clip-handoff frames.")

func _check_phase_three_transition_and_stale_guard() -> int:
	var root_node := Node3D.new()
	get_root().add_child(root_node)
	var hero := CharacterBody3D.new()
	root_node.add_child(hero)
	var campaign := CampaignDirector.new()
	campaign.set_save_persistence_enabled(false)
	var manager := CampaignBossManager.new()
	manager.configure(hero, campaign)
	root_node.add_child(manager)
	var started := manager.start_encounter(true)
	var boss := manager.get_boss()
	if boss == null or not boss.has_signal("boss_phase_changed"):
		manager.abort_encounter()
		root_node.queue_free()
		campaign.free()
		return _expect(false, "Boss must expose phase-transition signal for phase-three QA.")
	boss.emit_signal("boss_phase_changed", 2, 1)
	campaign.acknowledge_cutscene()
	boss.emit_signal("boss_phase_changed", 3, 2)
	boss.emit_signal("boss_phase_changed", 3, 2)
	boss.emit_signal("boss_phase_changed", 2, 1)
	var saved: Dictionary = campaign.get_save_data()
	var pending := campaign.get_pending_cutscene()
	var expected_position := hero.global_position + Vector3(-8.0, 0.0, -9.0)
	var passed := started and manager.get_current_phase() == 3
	passed = passed and manager.get_phase_transition_count() == 2
	passed = passed and int(saved.get("boss_phase_checkpoint", 0)) == 3
	passed = passed and str(pending.get("id", "")) == "campaign_boss_phase_3"
	passed = passed and manager.get_phase_title() == "FINAL DESPERATION"
	passed = passed and boss.global_position.is_equal_approx(expected_position)
	var handoff := CampaignClipQA.build_phase_three_handoff(manager, campaign, hero)
	var frame_count := 0
	for frame in handoff.get("frames", []):
		if bool(frame.get("passed", false)):
			frame_count += 1
	passed = passed and bool(handoff.get("passed", false)) and frame_count == 5
	print("CAMPAIGN_PHASE_THREE_CLIP_HANDOFF: ", handoff)
	manager.abort_encounter()
	root_node.queue_free()
	campaign.free()
	return _expect(passed, "Phase three must pass five visual handoff frames for checkpoint, phase-three burst, boss reposition, finale title and duplicate/stale-event guard.")

func _expect(condition: bool, message: String) -> int:
	if condition:
		return 0
	push_error(message)
	return 1
