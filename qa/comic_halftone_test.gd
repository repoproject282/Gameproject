extends SceneTree
## Source and material checks for the comic halftone shader.
const ComicToonShader: Shader = preload("res://materials/comic_toon.gdshader")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: int = 0
	var source: String = ComicToonShader.code
	failures += _check_source(source, "uniform float comic_dot_angle", "Halftone rotation control is missing.")
	failures += _check_source(source, "vec2 dot_cell = fract(rotated_dot_uv) - vec2(0.5)", "Halftone cells must use a repeating grid.")
	failures += _check_source(source, "float dot_distance = length(dot_cell)", "Halftone marks must remain circular.")
	failures += _check_source(source, "fwidth(dot_distance)", "Halftone edges must use derivative-based anti-aliasing.")
	failures += _check_source(source, "1.0 - dot_mask * comic_dot_strength", "Halftone strength must control dot contrast.")
	failures += _check_material_parameter()
	if failures == 0:
		print("COMIC_HALFTONE_QA: PASS (6 regression checks)")
	else:
		push_error("COMIC_HALFTONE_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_source(source: String, expected: String, message: String) -> int:
	if source.contains(expected):
		return 0
	push_error(message)
	return 1

func _check_material_parameter() -> int:
	var material := ShaderMaterial.new()
	material.shader = ComicToonShader
	material.set_shader_parameter("comic_dot_angle", 0.785398)
	var angle := float(material.get_shader_parameter("comic_dot_angle"))
	if is_equal_approx(angle, 0.785398):
		return 0
	push_error("Halftone angle must be adjustable through ShaderMaterial.")
	return 1
