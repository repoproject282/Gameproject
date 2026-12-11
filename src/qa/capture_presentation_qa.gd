extends Node

func _ready() -> void:
	var user_args := OS.get_cmdline_user_args()
	var capture_requested := false
	for arg in user_args:
		if str(arg).begins_with("--capture-"):
			capture_requested = true
			break
	if not capture_requested:
		queue_free()
		return
	var hud := get_tree().get_first_node_in_group("game_hud")
	var campaign_panel: Control = hud.get("campaign_panel") as Control if hud != null else null
	var panel_found := campaign_panel != null
	var panel_was_visible := panel_found and campaign_panel.visible
	if panel_found:
		campaign_panel.hide()
	await get_tree().process_frame
	var panel_hidden := panel_found and not campaign_panel.visible
	var passed := panel_found and panel_hidden
	print("CAPTURE_PRESENTATION_KEYFRAME=01|CLEAN_GAMEPLAY_VIEW")
	print("CAPTURE_PRESENTATION_OVERLAY_CHECK=%s|PANEL_FOUND=%s|WAS_VISIBLE=%s|HIDDEN=%s" % [
		"PASS" if passed else "FAIL",
		"YES" if panel_found else "NO",
		"YES" if panel_was_visible else "NO",
		"YES" if panel_hidden else "NO"
	])
	if not passed:
		push_error("Capture presentation QA requires the campaign panel to exist and remain hidden.")

	# The main scene already owns director startup for traversal, boss and UI captures.
	# World capture is intentionally handed off here after the clean presentation frame.
	if user_args.has("--capture-world-clip"):
		var clip_director_script := load("res://src/qa/clip_director.gd") as Script
		if clip_director_script == null:
			push_error("World clip director failed to load.")
			print("WORLD_CLIP_DIRECTOR_HANDOFF=FAIL")
			return
		var clip_director := clip_director_script.new() as Node
		if clip_director == null:
			push_error("World clip director did not instantiate a Node.")
			print("WORLD_CLIP_DIRECTOR_HANDOFF=FAIL|DIRECTOR=INVALID")
			return
		clip_director.name = "CaptureClipDirector"
		add_child(clip_director)
		var main_scene := get_parent()
		if main_scene == null or not main_scene.has_method("register_managed_capture_director"):
			push_error("World clip could not register its completion watchdog with the main scene.")
			print("WORLD_CLIP_DIRECTOR_HANDOFF=FAIL|WATCHDOG=UNAVAILABLE")
			return
		main_scene.call("register_managed_capture_director", clip_director)
		print("WORLD_CLIP_DIRECTOR_HANDOFF=PASS|WATCHDOG=REGISTERED")
