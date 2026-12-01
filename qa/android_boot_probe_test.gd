extends SceneTree

const MAIN_SCRIPT := preload("res://scripts/main.gd")

func _initialize() -> void:
	var main_node := MAIN_SCRIPT.new()
	root.add_child(main_node)
	var probe: Dictionary = main_node._create_android_boot_probe()
	var layer := probe.get("layer") as CanvasLayer
	var label := probe.get("label") as Label
	assert(layer != null and layer.layer == 100, "android_boot_probe_layer_is_topmost")
	assert(label != null and label.text.contains("WAITING FOR FIRST FRAME"), "android_boot_probe_initial_message")
	main_node._set_android_boot_probe_text(probe, "BOOT QA STAGE")
	assert(label.text == "BOOT QA STAGE", "android_boot_probe_stage_update")
	main_node.queue_free()
	print("ANDROID_BOOT_PROBE_QA_PASS")
	quit()
