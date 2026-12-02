extends RefCounted
## Deterministic visual-effects clip checks shared by the live VFX pool and QA runner.

const ComicOutlineShader = preload("res://materials/comic_outline.gdshader")
const ComicToonShader = preload("res://materials/comic_toon.gdshader")

static func run(pool: Node3D) -> Dictionary:
	var checks: Array[Dictionary] = []
	if pool == null or not is_instance_valid(pool):
		push_error("Visual clip VFX QA received an invalid pool.")
		return {"passed": false, "checks": checks}
	var required_methods: Array[String] = [
		"spawn_combat_impact",
		"get_last_impact_visual_telemetry",
		"get_pre_warmed_instance_count",
		"get_spawn_count",
		"get_active_effect_count"
	]
	for method_name in required_methods:
		if not pool.has_method(method_name):
			checks.append({"name": "vfx_api_" + method_name, "passed": false})
			push_error("Visual clip VFX QA missing pool method: " + method_name)
			return {"passed": false, "checks": checks}
	var tree := pool.get_tree()
	var hero := tree.get_first_node_in_group("player") as Node3D if tree != null else null
	if hero == null:
		checks.append({"name": "vfx_live_hero_available", "passed": false})
		push_error("Visual clip VFX QA could not resolve the live hero.")
		return {"passed": false, "checks": checks}
	var impact_position := hero.global_position + Vector3(0.0, 0.1, -1.1)
	pool.call("spawn_combat_impact", impact_position, 0.8, "low")
	var standard: Dictionary = pool.call("get_last_impact_visual_telemetry")
	var standard_valid := bool(standard.get("visible", false)) and str(standard.get("tier", "")) == "low"
	checks.append({"name": "vfx_standard_impact_ring", "passed": standard_valid})
	print("VISUALS_CLIP_KEYFRAME=05|STANDARD_IMPACT_RING")
	print("VISUALS_CLIP_STANDARD_IMPACT_CHECK=%s" % ("PASS" if standard_valid else "FAIL"))
	pool.call("spawn_combat_impact", impact_position, 2.0, "boss")
	var boss: Dictionary = pool.call("get_last_impact_visual_telemetry")
	var boss_color: Color = boss.get("color", Color.TRANSPARENT)
	var boss_valid := bool(boss.get("visible", false)) and str(boss.get("tier", "")) == "boss"
	boss_valid = boss_valid and float(boss.get("start_scale", 0.0)) > float(standard.get("start_scale", 999.0))
	boss_valid = boss_valid and boss_color.r >= 0.85 and boss_color.g <= 0.2 and boss_color.b <= 0.1
	boss_valid = boss_valid and float(boss.get("emission_energy", 0.0)) >= 1.6
	checks.append({"name": "vfx_boss_scale_and_emission", "passed": boss_valid})
	print("VISUALS_CLIP_KEYFRAME=06|BOSS_IMPACT_SCALE_AND_RED_EMISSION")
	print("VISUALS_CLIP_BOSS_IMPACT_PROFILE_CHECK=%s" % ("PASS" if boss_valid else "FAIL"))
	var hit_stop_deadline: Variant = pool.get("_hit_stop_until_msec")
	var boss_hit_stop_valid := Engine.time_scale <= 0.1
	boss_hit_stop_valid = boss_hit_stop_valid and hit_stop_deadline is int
	boss_hit_stop_valid = boss_hit_stop_valid and int(hit_stop_deadline) > Time.get_ticks_msec()
	checks.append({"name": "vfx_boss_impact_hit_stop", "passed": boss_hit_stop_valid})
	print("VISUALS_CLIP_KEYFRAME=09|BOSS_IMPACT_HIT_STOP_BEAT")
	print("VISUALS_CLIP_BOSS_HIT_STOP_CHECK=%s" % ("PASS" if boss_hit_stop_valid else "FAIL"))
	var pool_valid := int(pool.call("get_pre_warmed_instance_count")) >= 48
	pool_valid = pool_valid and int(pool.call("get_spawn_count")) >= 2
	pool_valid = pool_valid and int(pool.call("get_active_effect_count")) >= 2
	checks.append({"name": "vfx_prewarmed_pool_reuse", "passed": pool_valid})
	print("VISUALS_CLIP_KEYFRAME=07|PREWARMED_POOL_REUSE")
	print("VISUALS_CLIP_POOL_REUSE_CHECK=%s" % ("PASS" if pool_valid else "FAIL"))
	pool.call("spawn_arena_transition", 3, impact_position)
	var debris: Dictionary = pool.call("get_debris_burst_telemetry")
	var debris_valid := bool(debris.get("visible", false))
	debris_valid = debris_valid and int(debris.get("visible_instances", 0)) == 24
	debris_valid = debris_valid and float(debris.get("timer", 0.0)) > 0.0
	debris_valid = debris_valid and int(debris.get("capacity", 0)) == 24
	checks.append({"name": "vfx_boss_arena_transition_debris_burst", "passed": debris_valid})
	print("VISUALS_CLIP_KEYFRAME=08|BOSS_ARENA_TRANSITION_DEBRIS")
	print("VISUALS_CLIP_ARENA_DEBRIS_CHECK=%s" % ("PASS" if debris_valid else "FAIL"))
	var passed := standard_valid and boss_valid and boss_hit_stop_valid and pool_valid and debris_valid
	print("VISUALS_CLIP_VFX_ASSERTIONS=%s|COUNT=5" % ("PASS" if passed else "FAIL"))
	if not passed:
		push_error("Visual VFX clip failed one or more deterministic impact checks.")
	return {"passed": passed, "checks": checks}

static func run_surface_material_checks(kinds: Array[String], materials: Array[StandardMaterial3D]) -> Dictionary:
	var checks: Array[Dictionary] = []
	var profile_count := mini(kinds.size(), materials.size())
	var all_profiles_valid := kinds.size() == 9 and materials.size() == 9
	for index in range(profile_count):
		var kind := kinds[index]
		var material := materials[index]
		var albedo := material.albedo_texture
		var normal_map := material.normal_texture
		var albedo_size: Vector2i = albedo.get_size() if albedo != null else Vector2i.ZERO
		var normal_size: Vector2i = normal_map.get_size() if normal_map != null else Vector2i.ZERO
		var maps_valid := albedo != null and normal_map != null and material.normal_enabled and material.normal_scale > 0.0
		maps_valid = maps_valid and albedo_size == Vector2i(256, 256) and normal_size == Vector2i(256, 256)
		checks.append({"name":"surface_" + kind + "_albedo_normal_detail", "passed":maps_valid, "albedo_size":albedo_size, "normal_size":normal_size})
		all_profiles_valid = all_profiles_valid and maps_valid
		print("VISUALS_SURFACE_KEYFRAME=%02d|%s_DETAIL_MAPS" % [index, kind.to_upper()])
	var roughness_profiles_valid := true
	var ao_profiles_valid := true
	for index in range(profile_count):
		var profile := materials[index]
		var roughness_map := profile.roughness_texture
		var ao_map := profile.ao_texture
		var roughness_valid := roughness_map != null and roughness_map.get_size() == Vector2(256.0, 256.0)
		var ao_valid := profile.ao_enabled and ao_map != null and ao_map.get_size() == Vector2(256.0, 256.0)
		roughness_profiles_valid = roughness_profiles_valid and roughness_valid
		ao_profiles_valid = ao_profiles_valid and ao_valid
	checks.append({"name":"surface_roughness_map_coverage", "passed":roughness_profiles_valid})
	checks.append({"name":"surface_ambient_occlusion_map_coverage", "passed":ao_profiles_valid})
	print("VISUALS_SURFACE_ROUGHNESS_AO=%s|ROUGHNESS=%s|AO=%s" % [
		"PASS" if roughness_profiles_valid and ao_profiles_valid else "FAIL",
		str(roughness_profiles_valid), str(ao_profiles_valid)
	])

	var glass_material: StandardMaterial3D
	var metal_material: StandardMaterial3D
	for index in range(profile_count):
		if kinds[index] == "glass":
			glass_material = materials[index]
		elif kinds[index] == "metal":
			metal_material = materials[index]
	var pbr_response_valid := glass_material != null and metal_material != null
	if pbr_response_valid:
		pbr_response_valid = glass_material.roughness <= 0.22 and metal_material.metallic >= 0.6 and metal_material.roughness <= 0.45
	checks.append({"name":"surface_pbr_response_separation", "passed":pbr_response_valid})
	print("VISUALS_SURFACE_KEYFRAME=09|GLASS_AND_METAL_PBR_RESPONSE")
	var outline_code: String = ComicOutlineShader.code
	var outline_world_space_valid := outline_code.contains("world_vertex_coords")
	outline_world_space_valid = outline_world_space_valid and outline_code.contains("cull_front") and outline_code.contains("unshaded")
	outline_world_space_valid = outline_world_space_valid and outline_code.contains("VERTEX += normalize(NORMAL) * outline_width * 0.72;")
	checks.append({"name":"visual_comic_outline_world_space_thickness", "passed":outline_world_space_valid})
	print("VISUALS_SURFACE_KEYFRAME=10|WORLD_SPACE_COMIC_INK_THICKNESS")
	print("VISUALS_COMIC_OUTLINE_CHECK=%s" % ("PASS" if outline_world_space_valid else "FAIL"))
	var comic_code: String = ComicToonShader.code
	var comic_halftone_valid := comic_code.contains("comic_dot_strength * shadow_tone")
	comic_halftone_valid = comic_halftone_valid and comic_code.contains("comic_hatch_strength * shadow_tone")
	comic_halftone_valid = comic_halftone_valid and comic_code.contains("comic_grain_strength")
	comic_halftone_valid = comic_halftone_valid and comic_code.contains("comic_shadow_threshold")
	checks.append({"name":"visual_comic_halftone_hatching_print_grain", "passed":comic_halftone_valid})
	print("VISUALS_SURFACE_KEYFRAME=11|SHADOW_WEIGHTED_COMIC_PRINT")
	print("VISUALS_COMIC_MATERIAL_CHECK=%s" % ("PASS" if comic_halftone_valid else "FAIL"))

	var comic_pbr_maps_valid := comic_code.contains("uniform sampler2D roughness_texture")
	comic_pbr_maps_valid = comic_pbr_maps_valid and comic_code.contains("uniform sampler2D metallic_texture")
	comic_pbr_maps_valid = comic_pbr_maps_valid and comic_code.contains("texture(roughness_texture, tiled_uv).r")
	comic_pbr_maps_valid = comic_pbr_maps_valid and comic_code.contains("texture(metallic_texture, tiled_uv).r")
	checks.append({"name":"visual_comic_material_pbr_map_channels", "passed":comic_pbr_maps_valid})
	print("VISUALS_SURFACE_KEYFRAME=12|COMIC_PBR_ROUGHNESS_METALLIC_MAPS")
	print("VISUALS_COMIC_PBR_CHECK=%s" % ("PASS" if comic_pbr_maps_valid else "FAIL"))

	var passed := all_profiles_valid and pbr_response_valid and outline_world_space_valid
	passed = passed and comic_halftone_valid and comic_pbr_maps_valid and roughness_profiles_valid and ao_profiles_valid and checks.size() == 15
	var passed_count := 0
	for check in checks:
		if bool(check.get("passed", false)):
			passed_count += 1
	print("VISUALS_SURFACE_ASSERTIONS=%s|COUNT=%d|PASSED=%d" % ["PASS" if passed else "FAIL", checks.size(), passed_count])
	return {"passed":passed, "checks":checks}
