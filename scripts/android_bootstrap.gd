extends Control

const GAME_SCENE_PATH := "res://scenes/main.tscn"

var status_label: Label
var diagnostic_overlay: Control

func _ready() -> void:
	_build_boot_screen()
	call_deferred("_attach_persistent_diagnostic")
	status_label.text = "BOOT SCREEN ACTIVE\nPreparing game scene…"
	await get_tree().process_frame
	await get_tree().process_frame
	status_label.text = "LOADING MAIN SCENE\nIf startup fails, this screen will remain visible."
	var loaded_resource := ResourceLoader.load(GAME_SCENE_PATH)
	if not loaded_resource is PackedScene:
		status_label.text = "MAIN SCENE LOAD FAILED\n" + GAME_SCENE_PATH + "\nCheck Godot logs for script or resource errors."
		push_error("Bootstrap could not load the main PackedScene: " + GAME_SCENE_PATH)
		return
	var change_result: Error = get_tree().change_scene_to_packed(loaded_resource as PackedScene)
	if change_result != OK:
		status_label.text = "SCENE SWITCH FAILED\nError code: %s" % str(change_result)
		push_error("Bootstrap change_scene_to_packed failed: %s" % str(change_result))
	else:
		status_label.text = "MAIN SCENE ENTERED\nOverlay persists for 12 seconds. If black screen underneath, failure is post-switch."

func _build_boot_screen() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.045, 0.095, 1.0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var column := VBoxContainer.new()
	column.anchor_left = 0.08
	column.anchor_top = 0.30
	column.anchor_right = 0.92
	column.anchor_bottom = 0.70
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 24)
	add_child(column)
	var title := Label.new()
	title.text = "INVINCIBLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.35, 0.78, 1.0))
	column.add_child(title)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 24)
	status_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	column.add_child(status_label)

func _attach_persistent_diagnostic() -> void:
	var layer := CanvasLayer.new()
	layer.name = "AndroidStartupDiagnostic"
	layer.layer = 100
	get_tree().root.add_child(layer)
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(panel)
	for child in get_children():
		remove_child(child)
		panel.add_child(child)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 12.0
	panel.add_child(timer)
	timer.timeout.connect(func() -> void:
		status_label.text = "DIAGNOSTIC TIMEOUT\nMain scene switch was attempted. Overlay now dismisses."
		layer.queue_free()
	)
	timer.start()
