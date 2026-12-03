extends SceneTree
## Source and parameter regression checks for the HD graphic-novel environment material.
const EnvironmentShader: Shader = preload("res://materials/comic_environment.gdshader")
const ToonShader: Shader = preload("res://materials/comic_toon.gdshader")
const ArtDirection = preload("res://scripts/environment_art_direction.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var source := EnvironmentShader.code
	var art_source := FileAccess.get_file_as_string("res://scripts/environment_art_direction.gd")
	var checks := [
		_check(source.contains("diffuse_burley"), "Environment material must retain physically based diffuse lighting."),
		_check(source.contains("use_albedo_texture") and source.contains("sampler2D albedo_texture"), "HD painted albedo maps must be supported."),
		_check(source.contains("use_normal_texture") and source.contains("NORMAL_MAP_DEPTH"), "Surface relief maps must be supported."),
		_check(source.contains("use_orm_texture") and source.contains("ROUGHNESS = clamp"), "Packed AO/roughness/metallic maps must be supported."),
		_check(source.contains("ink_hatch_strength") and source.contains("fwidth"), "Ink hatching must be controllable and anti-aliased."),
		_check(source.contains("texture_scale") and source.contains("surface_grain"), "Texture density and restrained surface grain must be adjustable."),
		_check(source.contains("detail_fade_distance") and source.contains("length(VERTEX)"), "Environment fine detail must fade smoothly with view distance."),
		_check(source.contains("distance_detail_weight") and source.contains("NORMAL_MAP_DEPTH = 0.7 * mix"), "Environment normal and grain detail must fade without dropping base colour."),
		_check(ToonShader.code.contains("detail_fade_distance") and ToonShader.code.contains("length(VERTEX)"), "Comic character and prop shading must use distance-stable detail."),
		_check(ToonShader.code.contains("comic_dot_strength * shadow_tone * detail_fade") and ToonShader.code.contains("NORMAL_MAP_DEPTH = 0.42 * mix"), "Comic halftone and normal strength must fade at range."),
		_check(ArtDirection.surface_texture("asphalt") != ArtDirection.surface_texture("concrete"), "Road and concrete maps must be distinct."),
		_check(ArtDirection.surface_texture("brick") != ArtDirection.surface_texture("metal"), "Masonry and metal maps must be distinct."),
		_check(ArtDirection.surface_texture("pavers") != ArtDirection.surface_texture("concrete"), "Cut-stone pavers must differ from poured concrete."),
		_check(FileAccess.get_file_as_string("res://scripts/city_world.gd").contains("plaza_material") and FileAccess.get_file_as_string("res://scripts/city_world.gd").contains("pavers"), "Helix Plaza must use the dedicated cut-stone paver material."),
		_check(not art_source.contains("Color.ONE") and art_source.contains("static func ensure_sky(root: Node3D)"), "Environment art direction must compile and expose its sky setup method.")
	]
	var failures := 0
	for passed in checks:
		if not passed:
			failures += 1
	if failures == 0:
		print("COMIC_ENVIRONMENT_QA: PASS (15 source/material checks)")
	else:
		push_error("COMIC_ENVIRONMENT_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check(passed: bool, message: String) -> bool:
	if not passed:
		push_error(message)
	return passed
