extends Node
## Emits the exact CI log contract from a fresh rendered viewport sample.

func _ready() -> void:
	call_deferred("_report_viewport_pixels")

func _report_viewport_pixels() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var viewport_image := get_viewport().get_texture().get_image()
	var non_black_samples := 0
	if viewport_image != null and not viewport_image.is_empty():
		var sample_x := maxi(1, viewport_image.get_width() / 6)
		var sample_y := maxi(1, viewport_image.get_height() / 6)
		for y_index in range(1, 6):
			for x_index in range(1, 6):
				var pixel := viewport_image.get_pixel(mini(viewport_image.get_width() - 1, x_index * sample_x), mini(viewport_image.get_height() - 1, y_index * sample_y))
				if pixel.r > 0.025 or pixel.g > 0.025 or pixel.b > 0.025:
					non_black_samples += 1
	var pixels_valid := viewport_image != null and not viewport_image.is_empty() and non_black_samples > 0
	print("boot_preview_non_black_viewport_pixels: %s" % ("PASS" if pixels_valid else "FAIL"))
	if not pixels_valid:
		push_error("Boot preview contract found no sampled non-black viewport pixels.")
