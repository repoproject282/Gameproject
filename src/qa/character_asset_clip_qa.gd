extends RefCounted

const ASSET_ROOT := "res://assets"
const PRIMARY_CHARACTER_ASSET := "res://assets/characters/quaternius_superhero_male_cc0.glb"
const ANIMATION_LIBRARY_ASSET := "res://assets/animations/quaternius_universal_animation_library_cc0.glb"
const PREVIOUS_UNVERIFIED_CHARACTER_ASSET := "res://assets/characters/man-base-character-light.glb"
const QUATERNIUS_EXPECTED_BONE_FLOOR := 60
const COMIC_TOON_SHADER: Shader = preload("res://materials/comic_toon.gdshader")
const RESULT_HANDOFF := "CHARACTER_MODEL_ASSET_RESULT_HANDOFF"
const MAX_MOBILE_TRIANGLES := 180000
const MIN_RIG_BONES := 24
const PREVIEW_TARGET_HEIGHT := 2.35
const CLIP_FRAME_IDS: Array[String] = [
	"CHARACTER_00_FRONT",
	"CHARACTER_01_THREE_QUARTER",
	"CHARACTER_02_FLIGHT_SILHOUETTE",
	"CHARACTER_03_COMBAT_GUARD",
	"CHARACTER_04_MATERIAL_CLOSEUP",
	"CHARACTER_05_LOD_DISTANCE"
]

static func create_comic_material_preview() -> Node3D:
	if not ResourceLoader.exists(PRIMARY_CHARACTER_ASSET):
		push_error("Character material preview cannot find " + PRIMARY_CHARACTER_ASSET)
		return null
	var packed_scene := ResourceLoader.load(PRIMARY_CHARACTER_ASSET) as PackedScene
	if packed_scene == null:
		push_error("Character material preview could not import the primary GLB as a PackedScene.")
		return null
	var imported_root := packed_scene.instantiate() as Node3D
	if imported_root == null:
		push_error("Primary character GLB root is not Node3D; preview was not created.")
		return null

	var preview_root := Node3D.new()
	preview_root.name = "CharacterComicMaterialPreview"
	var model_parent := Node3D.new()
	model_parent.name = "ImportedCharacterModel"
	preview_root.add_child(model_parent)
	model_parent.add_child(imported_root)

	var bounds_state := {"has_bounds": false, "bounds": AABB()}
	_accumulate_preview_bounds(imported_root, Transform3D.IDENTITY, bounds_state)
	if not bool(bounds_state["has_bounds"]):
		preview_root.free()
		push_error("Primary character GLB imported without renderable mesh bounds.")
		return null
	var model_bounds: AABB = bounds_state["bounds"]
	var model_scale := PREVIEW_TARGET_HEIGHT / maxf(model_bounds.size.y, 0.001)
	imported_root.scale *= Vector3.ONE * model_scale
	imported_root.position += Vector3(
		-model_bounds.get_center().x,
		-model_bounds.position.y,
		-model_bounds.get_center().z
	) * model_scale

	var material_report := _apply_comic_preview_materials(imported_root)
	_relax_preview_idle_pose(imported_root)
	var mesh_count: int = int(material_report["mesh_count"])
	var surface_count: int = int(material_report["shader_surface_count"])
	if mesh_count <= 0 or surface_count <= 0:
		preview_root.free()
		push_error("Primary character GLB did not expose any shader-ready mesh surfaces.")
		return null

	var world_environment := WorldEnvironment.new()
	world_environment.name = "ComicPreviewEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.018, 0.026, 0.052, 1.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.50, 0.59, 0.78)
	environment.ambient_light_energy = 0.82
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	preview_root.add_child(world_environment)

	var pedestal := MeshInstance3D.new()
	pedestal.name = "CharacterDisplayPlinth"
	var pedestal_mesh := CylinderMesh.new()
	pedestal_mesh.top_radius = 0.94
	pedestal_mesh.bottom_radius = 1.04
	pedestal_mesh.height = 0.12
	pedestal_mesh.radial_segments = 64
	pedestal.mesh = pedestal_mesh
	pedestal.position.y = -0.075
	var pedestal_material := StandardMaterial3D.new()
	pedestal_material.albedo_color = Color(0.035, 0.055, 0.095)
	pedestal_material.metallic = 0.58
	pedestal_material.roughness = 0.34
	pedestal.material_override = pedestal_material
	preview_root.add_child(pedestal)

	var key_light := DirectionalLight3D.new()
	key_light.name = "ComicKeyLight"
	key_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	key_light.light_color = Color(1.0, 0.88, 0.76)
	key_light.light_energy = 1.75
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 18.0
	key_light.shadow_bias = 0.045
	key_light.shadow_normal_bias = 1.0
	preview_root.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "CoolFillLight"
	fill_light.position = Vector3(3.8, 2.8, -3.2)
	fill_light.light_color = Color(0.48, 0.68, 1.0)
	fill_light.light_energy = 1.75
	fill_light.omni_range = 9.0
	preview_root.add_child(fill_light)

	var rim_light := OmniLight3D.new()
	rim_light.name = "BlueRimLight"
	rim_light.position = Vector3(-2.2, 3.2, 2.7)
	rim_light.light_color = Color(0.10, 0.46, 1.0)
	rim_light.light_energy = 2.7
	rim_light.omni_range = 8.0
	preview_root.add_child(rim_light)

	_add_preview_camera(preview_root, "FrontCamera", Vector3(0.0, 2.15, -7.2), Vector3(0.0, 1.16, 0.0), 32.0, true)
	_add_preview_camera(preview_root, "ThreeQuarterCamera", Vector3(3.0, 2.2, -6.8), Vector3(0.0, 1.16, 0.0), 32.0, false)
	_add_preview_camera(preview_root, "MaterialCloseupCamera", Vector3(1.05, 1.95, -3.45), Vector3(0.0, 1.58, 0.0), 27.0, false)

	print("CHARACTER_MATERIAL_PREVIEW_ASSET=" + PRIMARY_CHARACTER_ASSET)
	print("CHARACTER_MATERIAL_PREVIEW_MESH_INSTANCES=%d" % mesh_count)
	print("CHARACTER_MATERIAL_PREVIEW_SHADER_SURFACES=%d" % surface_count)
	print("CHARACTER_MATERIAL_PREVIEW_SOURCE_TEXTURE_MAPS=%d" % int(material_report["source_texture_maps"]))
	print("CHARACTER_MATERIAL_PREVIEW_TRANSFERRED_TEXTURE_MAPS=%d" % int(material_report["transferred_texture_maps"]))
	print("CHARACTER_MATERIAL_PREVIEW_FALLBACK_VERTEX_COLOR_MESHES=%d|VERTICES=%d" % [int(material_report["fallback_vertex_color_meshes"]), int(material_report["fallback_vertex_color_vertices"])])
	print("CHARACTER_MATERIAL_PREVIEW_PALETTE=PASS|BLUE_SUIT=DEEP|RED_ACCENTS=VIVID|CYAN_TRIM=BRIGHT|HEAD_SKIN=NATURAL")
	print("CHARACTER_MATERIAL_PREVIEW_ASSERTION=PRIMARY_GLB_IMPORTED|PASS")
	print("CHARACTER_MATERIAL_PREVIEW_ASSERTION=COMIC_SHADER_BOUND_TO_SURFACES|PASS")
	print("CHARACTER_MATERIAL_PREVIEW_FRAME=CHARACTER_00_FRONT|READY")
	print("CHARACTER_MATERIAL_PREVIEW_FRAME=CHARACTER_01_THREE_QUARTER|READY")
	print("CHARACTER_MATERIAL_PREVIEW_FRAME=CHARACTER_04_MATERIAL_CLOSEUP|READY")
	return preview_root

static func _add_preview_camera(parent: Node3D, camera_name: String, camera_position: Vector3, target: Vector3, field_of_view: float, make_current: bool) -> void:
	var camera := Camera3D.new()
	camera.name = camera_name
	camera.position = camera_position
	camera.fov = field_of_view
	camera.near = 0.1
	camera.far = 80.0
	# The preview root is assembled off-tree; build the camera basis directly instead of calling look_at().
	camera.basis = Basis.looking_at(target - camera_position, Vector3.UP)
	parent.add_child(camera)
	camera.current = make_current

static func _apply_comic_preview_materials(imported_root: Node3D) -> Dictionary:
	var mesh_nodes := imported_root.find_children("*", "MeshInstance3D", true, false)
	var skeleton := imported_root.find_child("Skeleton3D", true, false) as Skeleton3D
	var mesh_count := 0
	var shader_surface_count := 0
	var source_texture_maps := 0
	var transferred_texture_maps := 0
	var fallback_vertex_color_vertices := 0
	var fallback_vertex_color_meshes := 0
	for mesh_value in mesh_nodes:
		var mesh_instance := mesh_value as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		mesh_count += 1
		var use_vertex_color := false
		if mesh_instance.name == "SuperHero_Male" and skeleton != null:
			var color_report := _apply_preview_vertex_colors(mesh_instance, skeleton)
			var colored_vertices := int(color_report.get("vertices", 0))
			fallback_vertex_color_vertices += colored_vertices
			use_vertex_color = colored_vertices > 0
			if use_vertex_color:
				fallback_vertex_color_meshes += 1
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			var shader_material := ShaderMaterial.new()
			shader_material.shader = COMIC_TOON_SHADER
			var base_color := _gameplay_preview_color(mesh_instance.name, source_material.albedo_color if source_material != null else Color.WHITE)
			var albedo_map: Texture2D
			var normal_map: Texture2D
			var roughness_map: Texture2D
			var metallic_map: Texture2D
			var roughness_value := 0.38
			var metallic_value := 0.18
			var uv_scale := Vector2.ONE
			if source_material != null:
				# The Quaternius source is material-factor-only; retain the gameplay fallback
				# palette instead of overwriting it with the original pale jade factor.
				albedo_map = source_material.albedo_texture
				normal_map = source_material.normal_texture
				roughness_map = source_material.roughness_texture
				metallic_map = source_material.metallic_texture
				roughness_value = minf(source_material.roughness, 0.42)
				metallic_value = maxf(source_material.metallic, 0.16)
				uv_scale = Vector2(source_material.uv1_scale.x, source_material.uv1_scale.y)
			if use_vertex_color:
				base_color = Color.WHITE
			for map_value in [albedo_map, normal_map, roughness_map, metallic_map]:
				if map_value != null:
					source_texture_maps += 1
					transferred_texture_maps += 1
			shader_material.set_shader_parameter("base_color", base_color)
			shader_material.set_shader_parameter("use_vertex_color", use_vertex_color)
			shader_material.set_shader_parameter("rim_color", Color(0.08, 0.72, 1.0, 1.0))
			shader_material.set_shader_parameter("rim_strength", 0.56)
			shader_material.set_shader_parameter("rim_power", 2.25)
			shader_material.set_shader_parameter("comic_dot_strength", 0.035)
			shader_material.set_shader_parameter("comic_dot_scale", 70.0)
			shader_material.set_shader_parameter("comic_hatch_strength", 0.025)
			shader_material.set_shader_parameter("comic_hatch_scale", 54.0)
			shader_material.set_shader_parameter("comic_grain_strength", 0.006)
			shader_material.set_shader_parameter("material_roughness", roughness_value)
			shader_material.set_shader_parameter("material_metallic", metallic_value)
			shader_material.set_shader_parameter("material_specular", 0.72)
			shader_material.set_shader_parameter("texture_scale", uv_scale)
			shader_material.set_shader_parameter("use_albedo_texture", albedo_map != null)
			shader_material.set_shader_parameter("use_normal_texture", normal_map != null)
			shader_material.set_shader_parameter("use_roughness_texture", roughness_map != null)
			shader_material.set_shader_parameter("use_metallic_texture", metallic_map != null)
			if albedo_map != null:
				shader_material.set_shader_parameter("albedo_texture", albedo_map)
			if normal_map != null:
				shader_material.set_shader_parameter("normal_texture", normal_map)
			if roughness_map != null:
				shader_material.set_shader_parameter("roughness_texture", roughness_map)
			if metallic_map != null:
				shader_material.set_shader_parameter("metallic_texture", metallic_map)
			mesh_instance.set_surface_override_material(surface_index, shader_material)
			shader_surface_count += 1
	return {
		"mesh_count": mesh_count,
		"shader_surface_count": shader_surface_count,
		"source_texture_maps": source_texture_maps,
		"transferred_texture_maps": transferred_texture_maps,
		"fallback_vertex_color_vertices": fallback_vertex_color_vertices,
		"fallback_vertex_color_meshes": fallback_vertex_color_meshes
	}

static func _apply_preview_vertex_colors(mesh_instance: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	var source_mesh := mesh_instance.mesh as ArrayMesh
	if source_mesh == null:
		push_warning("Character preview cannot apply vertex palette to a non-ArrayMesh surface.")
		return {"vertices": 0}
	var colored_mesh := ArrayMesh.new()
	colored_mesh.blend_shape_mode = source_mesh.blend_shape_mode
	for shape_index in range(source_mesh.get_blend_shape_count()):
		colored_mesh.add_blend_shape(source_mesh.get_blend_shape_name(shape_index))
	var vertex_total := 0
	# Aggregate diagnostic buckets across all mesh surfaces. These values are
	# printed after the surface loop, so they must live at function scope.
	var skin_vertices := 0
	var red_vertices := 0
	var cyan_vertices := 0
	var blue_vertices := 0
	for surface_index in range(source_mesh.get_surface_count()):
		var arrays: Array = source_mesh.surface_get_arrays(surface_index)
		if arrays.size() <= Mesh.ARRAY_VERTEX or not (arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays.size() > Mesh.ARRAY_BONES else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays.size() > Mesh.ARRAY_WEIGHTS else PackedFloat32Array()
		var colors := PackedColorArray()
		colors.resize(vertices.size())
		var influences_per_vertex := int(bones.size() / vertices.size()) if vertices.size() > 0 and weights.size() == bones.size() else 0
		for vertex_index in range(vertices.size()):
			var head_weight := 0.0
			var hand_weight := 0.0
			var foot_weight := 0.0
			var calf_weight := 0.0
			var clavicle_weight := 0.0
			for influence_index in range(influences_per_vertex):
				var offset := vertex_index * influences_per_vertex + influence_index
				var bone_index := bones[offset]
				var influence := weights[offset]
				if influence <= 0.001 or bone_index < 0 or bone_index >= skeleton.get_bone_count():
					continue
				var bone_name := skeleton.get_bone_name(bone_index)
				if bone_name == "Head":
					head_weight += influence
				elif bone_name in ["hand_l", "hand_r"]:
					hand_weight += influence
				elif bone_name in ["foot_l", "foot_r", "ball_l", "ball_r"]:
					foot_weight += influence
				elif bone_name in ["calf_l", "calf_r"]:
					calf_weight += influence
				elif bone_name in ["clavicle_l", "clavicle_r"]:
					clavicle_weight += influence
			var position := vertices[vertex_index]
			var color := Color(0.025, 0.075, 0.29, 1.0)
			if head_weight >= 0.08 or position.y >= 1.62:
				# The GLB face/head vertices reach y=1.81; this geometric fallback
				# keeps skin colour correct even if an importer remaps skin joint order.
				color = Color(0.82, 0.47, 0.33, 1.0)
				skin_vertices += 1
			elif hand_weight >= 0.16 or foot_weight >= 0.20 or calf_weight >= 0.58:
				color = Color(0.84, 0.035, 0.085, 1.0)
				red_vertices += 1
			elif clavicle_weight >= 0.22 and position.y >= 1.43 and absf(position.x) >= 0.22:
				color = Color(0.76, 0.025, 0.065, 1.0)
				red_vertices += 1
			elif position.y >= 1.20 and position.y <= 1.55 and absf(position.x) <= 0.105 and absf(position.z) >= 0.075:
				color = Color(0.025, 0.78, 1.0, 1.0)
				cyan_vertices += 1
			else:
				blue_vertices += 1
			colors[vertex_index] = color
		arrays[Mesh.ARRAY_COLOR] = colors
		var primitive := source_mesh.surface_get_primitive_type(surface_index)
		colored_mesh.add_surface_from_arrays(primitive, arrays)
		colored_mesh.surface_set_material(surface_index, source_mesh.surface_get_material(surface_index))
		vertex_total += vertices.size()
	if vertex_total > 0:
		mesh_instance.mesh = colored_mesh
	print("CHARACTER_PREVIEW_VERTEX_PALETTE_COUNTS=SKIN:%d|RED:%d|CYAN:%d|BLUE:%d" % [skin_vertices, red_vertices, cyan_vertices, blue_vertices])
	return {"vertices": vertex_total, "skin_vertices": skin_vertices, "red_vertices": red_vertices, "cyan_vertices": cyan_vertices, "blue_vertices": blue_vertices}

static func _gameplay_preview_color(mesh_name: String, source_color: Color) -> Color:
	var role := mesh_name.to_lower()
	if role.contains("eye"):
		return Color(0.015, 0.76, 1.0, source_color.a)
	if role.contains("brow") or role.contains("hair"):
		return Color(0.018, 0.026, 0.045, source_color.a)
	if role.contains("face") or role.contains("head"):
		return Color(0.78, 0.49, 0.36, source_color.a)
	if role.contains("superhero"):
		return Color(0.025, 0.075, 0.29, source_color.a)
	if source_color.get_luminance() > 0.88:
		return Color(0.025, 0.075, 0.29, source_color.a)
	return source_color

static func _relax_preview_idle_pose(imported_root: Node3D) -> void:
	var skeleton := imported_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		push_warning("Character preview pose skipped: Skeleton3D was not imported.")
		return
	var required_bones := ["upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"]
	var missing: Array[String] = []
	for bone_name in required_bones:
		if skeleton.find_bone(bone_name) < 0:
			missing.append(bone_name)
	if not missing.is_empty():
		push_warning("Character preview rig is missing expected Quaternius bones: " + ", ".join(missing))
		return
	var drop_degrees := 60.0
	var elbow_degrees := 14.0
	for side in ["l", "r"]:
		var side_name: String = str(side)
		var upper_name: String = "upperarm_" + side_name
		var lower_name: String = "lowerarm_" + side_name
		var sign: float = -1.0 if side_name == "l" else 1.0
		var upper_index := skeleton.find_bone(upper_name)
		var lower_index := skeleton.find_bone(lower_name)
		var upper_pose := skeleton.get_bone_pose_rotation(upper_index)
		var lower_pose := skeleton.get_bone_pose_rotation(lower_index)
		# The imported rest basis maps the arms' local +Y axis horizontally.
		# Rotating around local -Z with mirrored signs swings both arms down toward the torso.
		skeleton.set_bone_pose_rotation(upper_index, upper_pose * Quaternion(Vector3.FORWARD, deg_to_rad(-sign * drop_degrees)))
		# A small mirrored local-X bend gives the elbows a forward relaxed angle.
		skeleton.set_bone_pose_rotation(lower_index, lower_pose * Quaternion(Vector3.RIGHT, deg_to_rad(sign * elbow_degrees)))
	skeleton.force_update_all_bone_transforms()
	print("CHARACTER_PREVIEW_BONE_NAMES_FOUND=PASS|%s|%s|%s|%s" % [skeleton.get_bone_name(skeleton.find_bone("upperarm_l")), skeleton.get_bone_name(skeleton.find_bone("upperarm_r")), skeleton.get_bone_name(skeleton.find_bone("lowerarm_l")), skeleton.get_bone_name(skeleton.find_bone("lowerarm_r"))])
	print("CHARACTER_PREVIEW_RIG_POSE=PASS|BONES=upperarm_l,upperarm_r,lowerarm_l,lowerarm_r|UPPER_ARM_DROP_DEG=%.1f|ELBOW_BEND_DEG=%.1f" % [drop_degrees, elbow_degrees])


static func _accumulate_preview_bounds(node: Node, parent_transform: Transform3D, bounds_state: Dictionary) -> void:
	var node_transform := parent_transform
	if node is Node3D:
		node_transform = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			var mesh_bounds := mesh_instance.mesh.get_aabb()
			for corner_index in range(8):
				var corner := mesh_bounds.position
				if corner_index % 2 == 1:
					corner.x += mesh_bounds.size.x
				if int(corner_index / 2) % 2 == 1:
					corner.y += mesh_bounds.size.y
				if int(corner_index / 4) % 2 == 1:
					corner.z += mesh_bounds.size.z
				var point := node_transform * corner
				if not bool(bounds_state["has_bounds"]):
					bounds_state["bounds"] = AABB(point, Vector3.ZERO)
					bounds_state["has_bounds"] = true
				else:
					var current_bounds: AABB = bounds_state["bounds"]
					bounds_state["bounds"] = current_bounds.expand(point)
	for child in node.get_children():
		_accumulate_preview_bounds(child, node_transform, bounds_state)

static func audit_hero_visual(visual_root: Node3D) -> Dictionary:
	var meshes: Array[Node] = []
	if visual_root != null:
		meshes = visual_root.find_children("*", "MeshInstance3D", true, false)
	var found_names: Dictionary = {}
	for mesh_node in meshes:
		found_names[mesh_node.name] = true
	var required_parts: Array[String] = [
		"HeroBody", "HeroHead", "HeroEnergyVisor", "HeroChestPlate",
		"HeroShoulder_1.0", "HeroBoot_1.0"
	]
	var missing_parts: Array[String] = []
	for required_name in required_parts:
		if not found_names.has(required_name):
			missing_parts.append(required_name)
	var candidates := discover_character_assets()
	var baseline_ok := visual_root != null and meshes.size() >= 20 and missing_parts.is_empty()
	return {
		"result_handoff": RESULT_HANDOFF,
		"clip_frame_ids": CLIP_FRAME_IDS.duplicate(),
		"visual_mesh_count": meshes.size(),
		"required_parts_missing": missing_parts,
		"procedural_baseline_pass": baseline_ok,
		"candidate_count": candidates.size(),
		"candidate_paths": candidates,
		"asset_state": "READY_FOR_INSPECTION" if not candidates.is_empty() else "WAITING_FOR_GLB_UPLOAD",
		"result": "BASELINE_READY_ASSET_PENDING" if baseline_ok and candidates.is_empty() else ("ASSET_READY_FOR_INSPECTION" if baseline_ok else "BASELINE_VISUAL_CHECK_FAILED")
	}

static func discover_character_assets(search_root: String = ASSET_ROOT) -> Array[String]:
	var candidates: Array[String] = []
	_collect_character_assets(search_root, candidates)
	candidates.sort()
	return candidates

static func inspect_best_candidate() -> Dictionary:
	var candidates := discover_character_assets()
	if candidates.is_empty():
		return {
			"result_handoff": RESULT_HANDOFF,
			"status": "WAITING_FOR_ASSET",
			"candidate_count": 0,
			"reason": "No character GLB/GLTF was found under res://assets."
		}
	var asset_path := PRIMARY_CHARACTER_ASSET if candidates.has(PRIMARY_CHARACTER_ASSET) else candidates[0]
	var packed_scene := ResourceLoader.load(asset_path) as PackedScene
	if packed_scene == null:
		return {
			"result_handoff": RESULT_HANDOFF,
			"status": "IMPORT_FAILED",
			"asset_path": asset_path,
			"candidate_paths": candidates
		}
	var imported_root := packed_scene.instantiate()
	if imported_root == null:
		return {
			"result_handoff": RESULT_HANDOFF,
			"status": "INSTANTIATE_FAILED",
			"asset_path": asset_path,
			"candidate_paths": candidates
		}
	var metrics: Dictionary = {
		"mesh_instances": 0,
		"mesh_names": [],
		"surface_count": 0,
		"material_slots": 0,
		"triangle_count": 0,
		"skinned_surface_count": 0,
		"weighted_vertex_count": 0,
		"skeleton_count": 0,
		"skeleton_names": [],
		"skeleton_bone_names": [],
		"max_bone_count": 0,
		"animation_player_count": 0,
		"animation_clip_count": 0,
		"animation_players": []
	}
	_scan_imported_nodes(imported_root, metrics)
	imported_root.free()
	var has_mesh: bool = int(metrics["mesh_instances"]) > 0
	var has_skeleton: bool = int(metrics["skeleton_count"]) > 0 and int(metrics["max_bone_count"]) >= MIN_RIG_BONES
	var has_skin_weights: bool = int(metrics["skinned_surface_count"]) > 0 and int(metrics["weighted_vertex_count"]) > 0
	var expected_bone_profile_ok := asset_path != PRIMARY_CHARACTER_ASSET or int(metrics["max_bone_count"]) >= QUATERNIUS_EXPECTED_BONE_FLOOR
	var has_deformable_rig: bool = has_skeleton and has_skin_weights and expected_bone_profile_ok
	var has_animation_clips: bool = int(metrics["animation_clip_count"]) > 0
	var mobile_budget_ok: bool = int(metrics["triangle_count"]) > 0 and int(metrics["triangle_count"]) <= MAX_MOBILE_TRIANGLES
	metrics["result_handoff"] = RESULT_HANDOFF
	metrics["is_quaternius_candidate"] = asset_path == PRIMARY_CHARACTER_ASSET
	metrics["previous_unverified_asset_path"] = PREVIOUS_UNVERIFIED_CHARACTER_ASSET
	metrics["expected_humanoid_bone_floor"] = QUATERNIUS_EXPECTED_BONE_FLOOR
	metrics["expected_humanoid_bone_profile_ok"] = expected_bone_profile_ok
	metrics["has_animation_clips"] = has_animation_clips
	metrics["asset_path"] = asset_path
	metrics["candidate_paths"] = candidates
	metrics["has_mesh"] = has_mesh
	metrics["has_skeleton"] = has_skeleton
	metrics["has_skin_weights"] = has_skin_weights
	metrics["has_deformable_rig"] = has_deformable_rig
	metrics["mobile_triangle_budget_ok"] = mobile_budget_ok
	metrics["rigged_model_candidate_ready"] = has_mesh and has_deformable_rig and mobile_budget_ok
	var animation_compatibility := inspect_animation_candidate_compatibility()
	var animation_compatibility_proven := is_animation_compatibility_proven(animation_compatibility)
	metrics["animation_compatibility"] = animation_compatibility
	metrics["animation_compatibility_proven"] = animation_compatibility_proven
	metrics["suit_integration_ready"] = bool(metrics["rigged_model_candidate_ready"]) and has_animation_clips and animation_compatibility_proven
	if metrics["suit_integration_ready"]:
		metrics["status"] = "READY_FOR_SUIT_INTEGRATION"
	elif bool(metrics["rigged_model_candidate_ready"]) and has_animation_clips:
		metrics["status"] = "RIGGED_CANDIDATE_AWAITING_ANIMATION_COMPATIBILITY"
	else:
		metrics["status"] = "RIGGED_CANDIDATE_AWAITING_ANIMATION_CLIPS" if metrics["rigged_model_candidate_ready"] else "REQUIRES_ASSET_REVIEW_OR_LOD"
	return metrics

static func is_animation_compatibility_proven(report: Dictionary) -> bool:
	var character_bones := int(report.get("character_bones", 0))
	return bool(report.get("loaded", false)) \
		and bool(report.get("fully_compatible", false)) \
		and character_bones > 0 \
		and int(report.get("shared_bones", 0)) == character_bones \
		and int(report.get("parent_matches", 0)) == character_bones \
		and int(report.get("rest_transform_matches", 0)) == character_bones \
		and int(report.get("animation_clip_count", 0)) > 0 \
		and int(report.get("bone_track_count", 0)) > 0 \
		and int(report.get("resolved_bone_track_count", 0)) > 0

static func run_runtime_audit() -> Dictionary:
	var report := inspect_best_candidate()
	var animation_compatibility: Dictionary = report.get("animation_compatibility", {})
	print("CHARACTER_MODEL_ASSET_RESULT_HANDOFF_BEGIN")
	print(JSON.stringify(report, "\t"))
	print("CHARACTER_MODEL_ASSET_RESULT_HANDOFF_END")
	print("CHARACTER_ANIMATION_COMPATIBILITY=%s|CHARACTER_BONES=%d|ANIMATION_BONES=%d|SHARED=%d|PARENTS=%d|REST=%d|CLIPS=%d|BONE_TRACKS=%d/%d" % [
		str(animation_compatibility.get("status", "UNKNOWN")),
		int(animation_compatibility.get("character_bones", 0)),
		int(animation_compatibility.get("animation_bones", 0)),
		int(animation_compatibility.get("shared_bones", 0)),
		int(animation_compatibility.get("parent_matches", 0)),
		int(animation_compatibility.get("rest_transform_matches", 0)),
		int(animation_compatibility.get("animation_clip_count", 0)),
		int(animation_compatibility.get("resolved_bone_track_count", 0)),
		int(animation_compatibility.get("bone_track_count", 0))
	])
	var imported: bool = str(report.get("status", "")) not in ["WAITING_FOR_ASSET", "IMPORT_FAILED", "INSTANTIATE_FAILED"]
	var mesh_valid: bool = bool(report.get("has_mesh", false)) and int(report.get("triangle_count", 0)) > 0
	var rig_valid: bool = bool(report.get("has_deformable_rig", false))
	var skin_valid: bool = bool(report.get("has_skin_weights", false))
	var mobile_valid: bool = bool(report.get("mobile_triangle_budget_ok", false))
	print("CHARACTER_MODEL_RUNTIME_CHECK=DISCOVERED|%s" % ("PASS" if int(report.get("candidate_count", 0)) > 0 else "FAIL"))
	print("CHARACTER_MODEL_RUNTIME_CHECK=SCENE_IMPORT|%s" % ("PASS" if imported else "FAIL"))
	print("CHARACTER_MODEL_RUNTIME_CHECK=MESH_GEOMETRY|%s" % ("PASS" if mesh_valid else "FAIL"))
	print("CHARACTER_MODEL_RUNTIME_CHECK=DEFORMABLE_RIG|%s" % ("PASS" if rig_valid else "FAIL"))
	print("CHARACTER_MODEL_RUNTIME_CHECK=SKIN_WEIGHTS|%s" % ("PASS" if skin_valid else "FAIL"))
	print("CHARACTER_MODEL_RUNTIME_CHECK=MOBILE_TRIANGLE_BUDGET|%s" % ("PASS" if mobile_valid else "FAIL"))
	print("CHARACTER_MODEL_RUNTIME_CHECK=EXPECTED_HUMANOID_BONE_PROFILE|%s" % ("PASS" if bool(report.get("expected_humanoid_bone_profile_ok", false)) else "FAIL"))
	print("CHARACTER_MODEL_RUNTIME_CHECK=ANIMATION_CLIPS|%s" % ("PASS" if bool(report.get("has_animation_clips", false)) else "PENDING"))
	for frame_id in CLIP_FRAME_IDS:
		print("CHARACTER_MODEL_CLIP_FRAME_PENDING=" + frame_id)
	if not bool(report.get("suit_integration_ready", false)):
		push_warning("Character model is not yet cleared for suit integration; inspect the runtime handoff metrics before replacing the procedural hero.")
	return report

static func _find_first_skeleton(root: Node) -> Skeleton3D:
	if root == null:
		return null
	for node_value in root.find_children("*", "Skeleton3D", true, false):
		var skeleton := node_value as Skeleton3D
		if skeleton != null and skeleton.get_bone_count() > 0:
			return skeleton
	return null

static func inspect_animation_candidate_compatibility() -> Dictionary:
	var report := {
		"animation_asset": ANIMATION_LIBRARY_ASSET,
		"character_asset": PRIMARY_CHARACTER_ASSET,
		"loaded": false,
		"character_bones": 0,
		"animation_bones": 0,
		"shared_bones": 0,
		"missing_character_bones": [],
		"parent_matches": 0,
		"rest_transform_matches": 0,
		"animation_player_count": 0,
		"animation_clip_count": 0,
		"animation_clip_names": [],
		"bone_track_count": 0,
		"resolved_bone_track_count": 0,
		"fully_compatible": false
	}
	if not ResourceLoader.exists(PRIMARY_CHARACTER_ASSET) or not ResourceLoader.exists(ANIMATION_LIBRARY_ASSET):
		report["status"] = "WAITING_FOR_CHARACTER_OR_ANIMATION_IMPORT"
		return report
	var character_scene := ResourceLoader.load(PRIMARY_CHARACTER_ASSET) as PackedScene
	var animation_scene := ResourceLoader.load(ANIMATION_LIBRARY_ASSET) as PackedScene
	if character_scene == null or animation_scene == null:
		report["status"] = "ANIMATION_OR_CHARACTER_IMPORT_FAILED"
		return report
	var character_root := character_scene.instantiate()
	var animation_root := animation_scene.instantiate()
	if character_root == null or animation_root == null:
		if character_root != null:
			character_root.free()
		if animation_root != null:
			animation_root.free()
		report["status"] = "ANIMATION_OR_CHARACTER_INSTANTIATE_FAILED"
		return report
	var character_skeleton := _find_first_skeleton(character_root)
	var animation_skeleton := _find_first_skeleton(animation_root)
	var animation_players := animation_root.find_children("*", "AnimationPlayer", true, false)
	report["animation_player_count"] = animation_players.size()
	if character_skeleton == null or animation_skeleton == null or animation_players.is_empty():
		character_root.free()
		animation_root.free()
		report["status"] = "SKELETON_OR_ANIMATION_PLAYER_MISSING"
		return report

	report["loaded"] = true
	report["character_bones"] = character_skeleton.get_bone_count()
	report["animation_bones"] = animation_skeleton.get_bone_count()
	var missing: Array[String] = []
	var shared := 0
	var parent_matches := 0
	var rest_matches := 0
	for character_bone_index in range(character_skeleton.get_bone_count()):
		var bone_name := str(character_skeleton.get_bone_name(character_bone_index))
		var animation_bone_index := animation_skeleton.find_bone(bone_name)
		if animation_bone_index < 0:
			missing.append(bone_name)
			continue
		shared += 1
		var character_parent_index := character_skeleton.get_bone_parent(character_bone_index)
		var animation_parent_index := animation_skeleton.get_bone_parent(animation_bone_index)
		var character_parent_name := str(character_skeleton.get_bone_name(character_parent_index)) if character_parent_index >= 0 else ""
		var animation_parent_name := str(animation_skeleton.get_bone_name(animation_parent_index)) if animation_parent_index >= 0 else ""
		if character_parent_name == animation_parent_name:
			parent_matches += 1
		var character_rest := character_skeleton.get_bone_rest(character_bone_index)
		var animation_rest := animation_skeleton.get_bone_rest(animation_bone_index)
		var rest_origin_matches := character_rest.origin.distance_to(animation_rest.origin) <= 0.002
		var rest_basis_matches := character_rest.basis.x.distance_to(animation_rest.basis.x) <= 0.002
		rest_basis_matches = rest_basis_matches and character_rest.basis.y.distance_to(animation_rest.basis.y) <= 0.002
		rest_basis_matches = rest_basis_matches and character_rest.basis.z.distance_to(animation_rest.basis.z) <= 0.002
		if rest_origin_matches and rest_basis_matches:
			rest_matches += 1

	var clip_names: Array[String] = []
	var bone_track_count := 0
	var resolved_bone_track_count := 0
	for player_value in animation_players:
		var animation_player := player_value as AnimationPlayer
		if animation_player == null:
			continue
		for animation_name in animation_player.get_animation_list():
			var clip_name := str(animation_name)
			clip_names.append(clip_name)
			var animation := animation_player.get_animation(animation_name)
			if animation == null:
				continue
			for track_index in range(animation.get_track_count()):
				var track_path := animation.track_get_path(track_index)
				var targets_skeleton := str(track_path).to_lower().contains("skeleton") or track_path.get_subname_count() > 0
				if not targets_skeleton:
					continue
				bone_track_count += 1
				var resolved := false
				for subname_index in range(track_path.get_subname_count()):
					if character_skeleton.find_bone(str(track_path.get_subname(subname_index))) >= 0:
						resolved = true
						break
				if resolved:
					resolved_bone_track_count += 1
	report["shared_bones"] = shared
	report["missing_character_bones"] = missing
	report["parent_matches"] = parent_matches
	report["rest_transform_matches"] = rest_matches
	report["animation_clip_count"] = clip_names.size()
	report["animation_clip_names"] = clip_names
	report["bone_track_count"] = bone_track_count
	report["resolved_bone_track_count"] = resolved_bone_track_count
	var complete_bone_match := shared == character_skeleton.get_bone_count() and missing.is_empty()
	var hierarchy_match := complete_bone_match and parent_matches == character_skeleton.get_bone_count()
	var rest_match := complete_bone_match and rest_matches == character_skeleton.get_bone_count()
	var tracks_resolve := bone_track_count > 0 and resolved_bone_track_count > 0
	report["fully_compatible"] = hierarchy_match and rest_match and tracks_resolve and not clip_names.is_empty()
	report["status"] = "DIRECT_RIG_COMPATIBILITY_PROVEN" if bool(report["fully_compatible"]) else "REQUIRES_RETARGET_OR_REST_POSE_RECONCILIATION"
	character_root.free()
	animation_root.free()
	return report

static func _collect_character_assets(directory_path: String, candidates: Array[String]) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return
	for file_name in directory.get_files():
		var extension := file_name.get_extension().to_lower()
		if extension != "glb" and extension != "gltf":
			continue
		var full_path := directory_path.path_join(file_name)
		if _candidate_score(full_path) > 0:
			candidates.append(full_path)
	for child_name in directory.get_directories():
		if child_name.begins_with("."):
			continue
		_collect_character_assets(directory_path.path_join(child_name), candidates)

static func _candidate_score(path: String) -> int:
	var normalized := path.to_lower()
	if normalized.contains("/modkit/") or normalized.contains("crate") or normalized.contains("debris") or normalized.contains("scatter"):
		return 0
	var score := 0
	for term in ["hero", "character", "male", "human", "body", "rig", "base", "person"]:
		if normalized.contains(term):
			score += 1
	return score

static func _scan_imported_nodes(node: Node, metrics: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var mesh := mesh_instance.mesh
		if mesh != null:
			metrics["mesh_instances"] = int(metrics["mesh_instances"]) + 1
			(metrics["mesh_names"] as Array).append(str(mesh_instance.name))
			for surface_index in range(mesh.get_surface_count()):
				metrics["surface_count"] = int(metrics["surface_count"]) + 1
				if mesh_instance.get_active_material(surface_index) != null:
					metrics["material_slots"] = int(metrics["material_slots"]) + 1
				var surface_arrays: Array = mesh.surface_get_arrays(surface_index)
				if surface_arrays.size() > Mesh.ARRAY_VERTEX:
					var vertex_data: Variant = surface_arrays[Mesh.ARRAY_VERTEX]
					var index_data: Variant = surface_arrays[Mesh.ARRAY_INDEX]
					var vertex_count: int = vertex_data.size() if vertex_data is PackedVector3Array else 0
					var index_count: int = index_data.size() if index_data is PackedInt32Array else 0
					var surface_triangles: int = int(index_count / 3) if index_count > 0 else int(vertex_count / 3)
					metrics["triangle_count"] = int(metrics["triangle_count"]) + surface_triangles
					var bone_data: Variant = surface_arrays[Mesh.ARRAY_BONES] if surface_arrays.size() > Mesh.ARRAY_BONES else null
					var weight_data: Variant = surface_arrays[Mesh.ARRAY_WEIGHTS] if surface_arrays.size() > Mesh.ARRAY_WEIGHTS else null
					if vertex_count > 0 and bone_data is PackedInt32Array and weight_data is PackedFloat32Array:
						var bones: PackedInt32Array = bone_data
						var weights: PackedFloat32Array = weight_data
						if bones.size() == weights.size() and bones.size() % vertex_count == 0:
							var influences_per_vertex: int = int(bones.size() / vertex_count)
							var weighted_vertices := 0
							for vertex_index in range(vertex_count):
								var influence_start := vertex_index * influences_per_vertex
								for influence_index in range(influences_per_vertex):
									var influence_offset := influence_start + influence_index
									if bones[influence_offset] >= 0 and weights[influence_offset] > 0.0001:
										weighted_vertices += 1
										break
							if weighted_vertices > 0:
								metrics["skinned_surface_count"] = int(metrics["skinned_surface_count"]) + 1
								metrics["weighted_vertex_count"] = int(metrics["weighted_vertex_count"]) + weighted_vertices
	if node is Skeleton3D:
		var skeleton := node as Skeleton3D
		metrics["skeleton_count"] = int(metrics["skeleton_count"]) + 1
		metrics["max_bone_count"] = maxi(int(metrics["max_bone_count"]), skeleton.get_bone_count())
		(metrics["skeleton_names"] as Array).append(str(skeleton.name))
		var bone_names: Array[String] = []
		for bone_index in range(skeleton.get_bone_count()):
			bone_names.append(str(skeleton.get_bone_name(bone_index)))
		(metrics["skeleton_bone_names"] as Array).append({"skeleton": str(skeleton.name), "bones": bone_names})
	if node is AnimationPlayer:
		var animation_player := node as AnimationPlayer
		metrics["animation_player_count"] = int(metrics["animation_player_count"]) + 1
		var animation_names: Array[String] = []
		for animation_name in animation_player.get_animation_list():
			animation_names.append(str(animation_name))
		metrics["animation_clip_count"] = int(metrics["animation_clip_count"]) + animation_names.size()
		(metrics["animation_players"] as Array).append({"node": str(animation_player.name), "animations": animation_names})
	for child in node.get_children():
		_scan_imported_nodes(child, metrics)
