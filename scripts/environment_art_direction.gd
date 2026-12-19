extends RefCounted

const VisualsClipQA = preload("res://src/qa/visuals_clip_qa.gd")
## Shared environment art direction: atmospheric sky and physically distinct surface response.

static func ensure_sky(root: Node3D) -> void:
	# Reuse the gameplay scene's environment when called by a streamed child such as CityWorld.
	# A second WorldEnvironment in the same viewport competes with the scene-wide environment.
	var environment_owner: Node = root
	var world: WorldEnvironment
	while environment_owner != null and world == null:
		world = environment_owner.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if world == null:
			world = environment_owner.get_node_or_null("GameplayWorldEnvironment") as WorldEnvironment
		if world == null:
			environment_owner = environment_owner.get_parent()
	var configure_environment := world == null or world.name == "GameplayWorldEnvironment"
	if configure_environment:
		var sky_material := ProceduralSkyMaterial.new()
		sky_material.sky_top_color = Color(0.055, 0.080, 0.185)
		sky_material.sky_horizon_color = Color(0.205, 0.315, 0.485)
		sky_material.sky_curve = 0.24
		sky_material.ground_bottom_color = Color(0.024, 0.035, 0.076)
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
		sky_material.ground_curve = 0.18
		sky_material.sun_angle_max = 22.0
		sky_material.sun_curve = 0.10
		var sky := Sky.new()
		sky.sky_material = sky_material
		var environment := Environment.new()
		environment.background_mode = Environment.BG_SKY
		environment.sky = sky
		var mobile_forward_profile := RenderingServer.get_current_rendering_method() == "mobile"
		# Forward Mobile's measured capture was materially darker than Compatibility
		# with background-derived ambient fill and ACES. Use a restrained color-fill
		# plus Filmic exposure compensation on Mobile only; keep Compatibility unchanged.
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if mobile_forward_profile else Environment.AMBIENT_SOURCE_BG
		environment.ambient_light_color = Color(0.44, 0.55, 0.76)
		environment.ambient_light_energy = 1.12 if mobile_forward_profile else 0.82
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		environment.tonemap_exposure = 1.32 if mobile_forward_profile else 1.08
		environment.fog_enabled = true
		environment.fog_light_color = sky_material.sky_horizon_color
		environment.fog_light_energy = 0.82 if mobile_forward_profile else 0.68
		environment.fog_density = 0.00095
		environment.fog_depth_begin = 120.0
		environment.fog_depth_end = 520.0
		environment.fog_sky_affect = 0.88
		environment.glow_enabled = true
		environment.glow_intensity = 0.24
		environment.glow_bloom = 0.06
		environment.glow_hdr_threshold = 1.48
		environment.adjustment_enabled = true
		environment.adjustment_brightness = 1.04 if mobile_forward_profile else 1.00
		environment.adjustment_contrast = 1.03 if mobile_forward_profile else 1.02
		environment.adjustment_saturation = 1.06 if mobile_forward_profile else 1.05
		if world == null:
			world = WorldEnvironment.new()
			world.name = "WorldEnvironment"
			root.add_child(world)
		world.environment = environment
		print("CITY_ENVIRONMENT_HANDOFF=PASS|MODE=%s" % ("CREATED" if environment_owner == null else "REUSED_GAMEPLAY"))

	# Reuse the existing scene sun when this helper is invoked from a child district.
	# This keeps a single directional key light rather than stacking two shadowed suns.
	var light_owner: Node = root
	var key_light: DirectionalLight3D
	while light_owner != null and key_light == null:
		key_light = light_owner.get_node_or_null("ArtDirection_KeyLight") as DirectionalLight3D
		if key_light == null:
			key_light = light_owner.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
		if key_light == null:
			light_owner = light_owner.get_parent()
	if key_light == null:
		key_light = DirectionalLight3D.new()
		key_light.name = "ArtDirection_KeyLight"
		root.add_child(key_light)
	key_light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	key_light.light_color = Color(0.68, 0.80, 1.0)
	key_light.light_energy = 1.62 if RenderingServer.get_current_rendering_method() == "mobile" else 1.55
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 92.0
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	key_light.directional_shadow_split_1 = 0.08
	key_light.directional_shadow_split_2 = 0.22
	key_light.directional_shadow_split_3 = 0.48
	key_light.shadow_bias = 0.040
	key_light.shadow_normal_bias = 0.90
	key_light.shadow_blur = 0.70
	if OS.get_cmdline_user_args().has("--capture-visuals-clip"):
		var surface_kinds: Array[String] = ["asphalt", "concrete", "pavers", "brick", "glass", "metal", "foliage", "wood", "paint"]
		var sample_materials: Array[StandardMaterial3D] = []
		for surface_kind in surface_kinds:
			var sample_material := StandardMaterial3D.new()
			apply_surface_profile(sample_material, surface_kind)
			sample_materials.append(sample_material)
		var surface_report: Dictionary = VisualsClipQA.run_surface_material_checks(surface_kinds, sample_materials)
		print("VISUALS_SURFACE_HANDOFF=%s|CHECKS=%d" % ["PASS" if bool(surface_report.get("passed", false)) else "FAIL", sample_materials.size()])
		assert(bool(surface_report.get("passed", false)), "Procedural surface detail-map QA failed.")

static var _surface_texture_cache: Dictionary = {}
static var _surface_normal_cache: Dictionary = {}
static var _surface_roughness_cache: Dictionary = {}
static var _surface_ao_cache: Dictionary = {}

static func surface_texture(kind: String) -> Texture2D:
	if _surface_texture_cache.has(kind):
		return _surface_texture_cache[kind] as Texture2D
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in range(256):
		for x in range(256):
			var grain := sin(float(x) * 0.173 + sin(float(y) * 0.037) * 2.1)
			var fine := sin(float(x * 13 + y * 7) * 0.071)
			var colour := Color(0.5, 0.5, 0.5)
			match kind:
				"brick":
					var row := y / 32
					var stagger := 16 if row % 2 == 1 else 0
					var local_x := (x + stagger) % 64
					var local_y := y % 32
					var mortar := local_x < 3 or local_y < 3
					var variation := 0.88 + grain * 0.075 + fine * 0.035
					colour = Color(0.34, 0.13, 0.095) * (0.72 if mortar else variation)
				"pavers":
					var row := y / 32
					var stagger := 24 if row % 2 == 1 else 0
					var local_x := (x + stagger) % 48
					var local_y := y % 32
					var joint := local_x < 2 or local_y < 2
					var slab := 0.49 + grain * 0.045 + fine * 0.025
					colour = Color(0.43, 0.45, 0.47) * (0.66 if joint else slab)
				"asphalt":
					var aggregate := 0.5 + 0.5 * sin(float(x * 17 + y * 29) * 0.19 + grain * 2.0)
					var patch := 0.5 + 0.5 * sin(float(x) * 0.045 + sin(float(y) * 0.052) * 2.2)
					var value := 0.16 + aggregate * 0.075 + patch * 0.035 + fine * 0.018
					colour = Color(value * 0.88, value * 0.94, value)
				"concrete":
					var mottling := 0.5 + 0.5 * sin(float(x) * 0.061 + sin(float(y) * 0.043) * 2.7)
					var pores := 0.5 + 0.5 * sin(float(x * 11 + y * 19) * 0.13)
					var value := 0.43 + mottling * 0.075 + pores * 0.035 + fine * 0.025
					colour = Color(value * 0.94, value * 0.96, value)
				"glass":
					var streak := 0.5 + 0.5 * sin(float(x) * 0.045 + sin(float(y) * 0.018) * 2.4)
					var mullion := 0.18 if x % 64 < 3 or y % 96 < 3 else 0.0
					colour = Color(0.045 + streak * 0.055, 0.13 + streak * 0.12, 0.20 + streak * 0.17) + Color(mullion, mullion, mullion, 0.0)
				"metal":
					var brushed := 0.5 + 0.5 * sin(float(y) * 0.82 + grain * 1.6)
					colour = Color(0.30, 0.34, 0.40) * (0.78 + brushed * 0.28 + fine * 0.035)
				"foliage":
					var patch := sin(float(x) * 0.11 + sin(float(y) * 0.07) * 3.0) * sin(float(y) * 0.13)
					colour = Color(0.075, 0.24, 0.12) + Color(0.045, 0.17, 0.075) * (patch * 0.5 + 0.5) + Color(1.0, 1.0, 1.0) * fine * 0.025
				"wood":
					var grain_line := 0.5 + 0.5 * sin(float(y) * 0.12 + sin(float(x) * 0.025) * 3.2 + sin(float(x) * 0.009) * 2.0)
					colour = Color(0.24, 0.13, 0.065) * (0.68 + grain_line * 0.62 + fine * 0.035)
				"paint":
					var enamel := 0.5 + 0.5 * sin(float(x) * 0.032 + sin(float(y) * 0.027) * 2.0)
					colour = Color(0.43, 0.48, 0.56) * (0.94 + enamel * 0.07 + fine * 0.018)
			image.set_pixel(x, y, Color(colour.r, colour.g, colour.b, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_surface_texture_cache[kind] = texture
	return texture

static func surface_roughness_texture(kind: String) -> Texture2D:
	if _surface_roughness_cache.has(kind):
		return _surface_roughness_cache[kind] as Texture2D
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in range(256):
		for x in range(256):
			var grain := sin(float(x * 9 + y * 13) * 0.083 + sin(float(y) * 0.047) * 1.8)
			var fine := sin(float(x * 31 + y * 17) * 0.21)
			var value := 0.78
			match kind:
				"asphalt":
					# Damp broad patches with finer roughness variation for wet-road highlights.
					value = 0.62 + grain * 0.095 + fine * 0.040
				"concrete":
					value = 0.91 + grain * 0.035 + fine * 0.012
				"pavers":
					var joint := (x % 48 < 2 or y % 32 < 2)
					value = 0.88 if joint else 0.80 + grain * 0.035 + fine * 0.012
				"brick":
					var row := y / 32
					var stagger := 16 if row % 2 == 1 else 0
					var joint := ((x + stagger) % 64 < 3 or y % 32 < 3)
					value = 0.92 if joint else 0.84 + grain * 0.035
				"glass":
					value = 0.16 + absf(grain) * 0.035
				"metal":
					value = 0.38 + sin(float(y) * 0.82) * 0.045 + fine * 0.012
				"foliage":
					value = 0.93 + grain * 0.025
				"wood":
					value = 0.84 + sin(float(y) * 0.12 + grain) * 0.055 + fine * 0.01
				"paint":
					value = 0.52 + grain * 0.025 + fine * 0.012
			value = clampf(value, 0.04, 1.0)
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_surface_roughness_cache[kind] = texture
	return texture

static func surface_ao_texture(kind: String) -> Texture2D:
	if _surface_ao_cache.has(kind):
		return _surface_ao_cache[kind] as Texture2D
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in range(256):
		for x in range(256):
			var value := 0.90
			var fine := sin(float(x * 7 + y * 11) * 0.11) * 0.025
			match kind:
				"brick":
					var row := y / 32
					var stagger := 16 if row % 2 == 1 else 0
					value = 0.34 if (x + stagger) % 64 < 3 or y % 32 < 3 else 0.90 + fine
				"pavers":
					value = 0.30 if x % 48 < 2 or y % 32 < 2 else 0.89 + fine
				"asphalt":
					value = 0.78 + fine
				"concrete":
					value = 0.86 + fine
				"metal":
					value = 0.94 + fine * 0.5
				"wood":
					value = 0.90 + fine
				"glass":
					value = 1.0
				"foliage":
					value = 0.76 + fine
				"paint":
					value = 0.95 + fine * 0.5
			value = clampf(value, 0.12, 1.0)
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_surface_ao_cache[kind] = texture
	return texture

static func surface_normal_texture(kind: String) -> Texture2D:
	if _surface_normal_cache.has(kind):
		return _surface_normal_cache[kind] as Texture2D
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var strength := 8.0
	if kind in ["brick", "pavers"]:
		strength = 13.0
	elif kind == "glass":
		strength = 3.0
	elif kind == "metal":
		strength = 10.0
	elif kind == "foliage":
		strength = 7.0
	for y in range(256):
		for x in range(256):
			var left := _surface_height((x + 255) % 256, y, kind)
			var right := _surface_height((x + 1) % 256, y, kind)
			var up := _surface_height(x, (y + 255) % 256, kind)
			var down := _surface_height(x, (y + 1) % 256, kind)
			var normal := Vector3((left - right) * strength, (down - up) * strength, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_surface_normal_cache[kind] = texture
	return texture

static func _surface_height(x: int, y: int, kind: String) -> float:
	var grain := sin(float(x) * 0.173 + sin(float(y) * 0.037) * 2.1)
	var fine := sin(float(x * 13 + y * 7) * 0.071)
	match kind:
		"brick":
			var row := y / 32
			var stagger := 16 if row % 2 == 1 else 0
			var local_x := (x + stagger) % 64
			return 0.18 if local_x < 3 or y % 32 < 3 else 0.52 + grain * 0.025 + fine * 0.012
		"pavers":
			var row := y / 32
			var stagger := 24 if row % 2 == 1 else 0
			var local_x := (x + stagger) % 48
			return 0.2 if local_x < 2 or y % 32 < 2 else 0.50 + grain * 0.018 + fine * 0.01
		"asphalt":
			return 0.48 + sin(float(x * 17 + y * 29) * 0.19 + grain * 2.0) * 0.035 + fine * 0.018
		"concrete":
			return 0.5 + sin(float(x) * 0.061 + sin(float(y) * 0.043) * 2.7) * 0.025 + fine * 0.018
		"glass":
			return 0.5 + sin(float(x) * 0.045 + sin(float(y) * 0.018) * 2.4) * 0.06
		"metal":
			return 0.5 + sin(float(y) * 0.82 + grain * 1.6) * 0.045 + fine * 0.012
		"foliage":
			return 0.5 + sin(float(x) * 0.11 + sin(float(y) * 0.07) * 3.0) * sin(float(y) * 0.13) * 0.06 + fine * 0.02
		"wood":
			return 0.5 + sin(float(y) * 0.12 + sin(float(x) * 0.025) * 3.2 + sin(float(x) * 0.009) * 2.0) * 0.07 + fine * 0.012
		"paint":
			return 0.5 + sin(float(x) * 0.032 + sin(float(y) * 0.027) * 2.0) * 0.018 + fine * 0.008
	return 0.5

static func apply_surface_profile(material: StandardMaterial3D, kind: String) -> void:
	if kind in ["asphalt", "concrete", "pavers", "brick", "glass", "metal", "foliage", "wood", "paint"]:
		material.albedo_texture = surface_texture(kind)
		material.normal_enabled = true
		material.normal_texture = surface_normal_texture(kind)
		material.normal_scale = 0.12 if kind == "glass" else (0.28 if kind == "paint" else 0.38)
		material.roughness_texture = surface_roughness_texture(kind)
		material.ao_enabled = true
		material.ao_texture = surface_ao_texture(kind)
		material.ao_light_affect = 0.42
	match kind:
		"asphalt":
			material.roughness = 0.96
			material.metallic = 0.0
			material.uv1_scale = Vector3(4.0, 4.0, 1.0)
		"concrete":
			material.roughness = 0.9
			material.metallic = 0.0
			material.uv1_scale = Vector3(2.2, 2.2, 1.0)
		"pavers":
			material.roughness = 0.88
			material.metallic = 0.0
			material.uv1_scale = Vector3(3.0, 3.0, 1.0)
		"brick":
			material.roughness = 0.92
			material.metallic = 0.0
			material.uv1_scale = Vector3(1.6, 1.6, 1.0)
		"glass":
			material.roughness = 0.18
			material.metallic = 0.12
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		"metal":
			material.roughness = 0.38
			material.metallic = 0.72
		"foliage":
			material.roughness = 0.94
			material.metallic = 0.0
		"wood":
			material.roughness = 0.86
			material.metallic = 0.0
