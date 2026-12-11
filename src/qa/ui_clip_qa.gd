extends Node
## One-shot live HUD touch-target and controller-focus handoff.

const REQUIRED_TABS: Array[String] = ["FLIGHT", "COMBAT", "RESILIENCE", "SUIT_MODS"]
const MIN_ACTION_HEIGHT := 48.0

func _ready() -> void:
	call_deferred("_audit_progression_hud")

func _audit_progression_hud() -> void:
	var hud := get_tree().get_first_node_in_group("game_hud")
	var report := build_progression_handoff(hud)
	var frames: Array = report.get("frames", [])
	var passed_count := 0
	for frame_value in frames:
		var frame: Dictionary = frame_value
		if bool(frame.get("passed", false)):
			passed_count += 1
	var total_count := frames.size()
	var all_passed := bool(report.get("passed", false))
	print("UI_CLIP_ASSERTIONS=%s|COUNT=%d|PASSED=%d" % ["PASS" if all_passed else "FAIL", total_count, passed_count])
	for frame_value in frames:
		var frame: Dictionary = frame_value
		print("UI_CLIP_FRAME=%s|%s" % [str(frame.get("id", "UNKNOWN")), "PASS" if bool(frame.get("passed", false)) else "FAIL"])
	print("UI_CLIP_RESULT=%s" % ("PASS" if all_passed else "FAIL"))
	assert(all_passed, "Progression HUD touch/focus QA handoff failed.")
	queue_free()

static func build_progression_handoff(hud: Node) -> Dictionary:
	if hud == null or not is_instance_valid(hud):
		return {"topic":"ui_progression_touch_focus","frames":[{"id":"UI_PG_01_HUD_PRESENT","passed":false}],"passed":false}
	var panel := hud.get("progression_panel") as PanelContainer
	var tabs := hud.get("progression_tabs") as Control
	var skill_list := hud.get("progression_list") as Control
	var frames: Array[Dictionary] = []
	frames.append({"id":"UI_PG_01_PROGRESS_PANEL_READY","passed":panel != null and is_instance_valid(panel) and tabs != null and skill_list != null})
	var tab_count := 0
	var active_tab: Button
	if tabs != null:
		for category in REQUIRED_TABS:
			var tab := tabs.get_node_or_null(NodePath("ProgressionTab_" + category)) as Button
			if tab != null:
				tab_count += 1
				if category == str(hud.get("progression_category")):
					active_tab = tab
	frames.append({"id":"UI_PG_02_FOUR_CATEGORY_TABS","passed":tab_count == REQUIRED_TABS.size()})
	var action_buttons: Array[Button] = []
	var touch_targets_ok := skill_list != null
	if skill_list != null:
		for child in skill_list.get_children():
			var button := child as Button
			if button == null or not button.name.begins_with("Skill_"):
				continue
			action_buttons.append(button)
			touch_targets_ok = touch_targets_ok and button.custom_minimum_size.y >= MIN_ACTION_HEIGHT
			touch_targets_ok = touch_targets_ok and button.focus_mode == Control.FOCUS_ALL
	frames.append({"id":"UI_PG_03_SKILL_TOUCH_TARGETS","passed":not action_buttons.is_empty() and touch_targets_ok})
	var first_enabled: Button
	var last_enabled: Button
	for button in action_buttons:
		if button.disabled:
			continue
		if first_enabled == null:
			first_enabled = button
		last_enabled = button
	var focus_loop_ok := active_tab != null and first_enabled != null and last_enabled != null
	if focus_loop_ok:
		focus_loop_ok = not active_tab.focus_neighbor_top.is_empty() and not active_tab.focus_neighbor_bottom.is_empty()
		focus_loop_ok = focus_loop_ok and not first_enabled.focus_neighbor_top.is_empty() and not last_enabled.focus_neighbor_bottom.is_empty()
	frames.append({"id":"UI_PG_04_CONTROLLER_FOCUS_LOOP","passed":focus_loop_ok})
	var summary := hud.get("progression_summary") as Label
	var effects := hud.get("progression_effects_label") as Label
	var live_output_ok := summary != null and effects != null and not summary.text.is_empty() and not effects.text.is_empty()
	frames.append({"id":"UI_PG_05_LIVE_PROGRESS_SUMMARY","passed":live_output_ok})
	var passed := true
	for frame in frames:
		passed = passed and bool(frame.get("passed", false))
	return {"topic":"ui_progression_touch_focus","frames":frames,"passed":passed}
