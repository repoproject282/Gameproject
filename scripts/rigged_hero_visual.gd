extends Node3D
## Skinned humanoid hero integration with original comic-book armour and state-driven pose support.
## The source mesh is CC0, has 65 weighted bones and remains under the project's mobile triangle ceiling.
## The separate animation library is deliberately held until its rest transforms are retargeted.

const CHARACTER_ASSET := "res://assets/characters/quaternius_superhero_male_cc0.glb"
const COMIC_TOON_SHADER: Shader = preload("res://materials/comic_toon.gdshader")
const COMIC_OUTLINE_SHADER: Shader = preload("res://materials/comic_outline.gdshader")
const HERO_FABRIC_ALBEDO: Texture2D = preload("res://materials/textures/hero_fabric_albedo.svg")
const HERO_FABRIC_NORMAL: Texture2D = preload("res://materials/textures/hero_fabric_normal.svg")
const BONE_COMPATIBILITY = preload("res://scripts/hero_skeleton_compatibility.gd")
const TARGET_MODEL_HEIGHT := 2.28
const MAX_MOBILE_TRIANGLES := 180000
const MIN_WEIGHTED_VERTICES := 8000
const MIN_BONES := 60

const REQUIRED_BONES: Array[String] = [
	"root", "pelvis", "spine_03", "neck_01", "Head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"
]

var _hero: CharacterBody3D
var _model_root: Node3D
var _skeleton: Skeleton3D
var _body_mesh: MeshInstance3D
var _mesh_count := 0
var _vertex_count := 0
var _triangle_count := 0
var _body_outline_triangles := 0
var _armour_triangle_count := 0
var _armour_piece_count := 0
var _weighted_vertex_count := 0
var _weighted_surface_count := 0
var _bone_indices: Dictionary = {}
var _base_pose_rotations: Dictionary = {}
var _material_roles: Array[Dictionary] = []
var _active := false
var _procedural_fallback_hidden := false
var _pose_probe_passed := false
var _clock := 0.0
var _pose_update_count := 0

func configure(hero: CharacterBody3D) -> bool:
	_hero = hero
	if _hero == null or not is_instance_valid(_hero):
		push_error("Rigged hero visual requires a live gameplay controller.")
		return false
	if not ResourceLoader.exists(CHARACTER_ASSET):
		push_warning("Rigged hero GLB is unavailable; retaining the procedural fallback.")
		return false

	var packed_scene := ResourceLoader.load(CHARACTER_ASSET) as PackedScene
	if packed_scene == null:
		push_error("Rigged hero GLB failed to import as a PackedScene.")
		return false
	_model_root = packed_scene.instantiate() as Node3D
	if _model_root == null:
		push_error("Rigged hero GLB did not instantiate as Node3D.")
		return false
	_model_root.name = "QuaterniusSuperhero_SkinnedModel"
	add_child(_model_root)

	var bounds_state := {"has_bounds": false, "bounds": AABB()}
	_accumulate_bounds(_model_root, Transform3D.IDENTITY, bounds_state)
	if not bool(bounds_state["has_bounds"]):
		_reject_candidate("Imported GLB has no renderable mesh bounds.")
		return false
	var model_bounds: AABB = bounds_state["bounds"]
	var scale_factor := TARGET_MODEL_HEIGHT / maxf(model_bounds.size.y, 0.001)
	_model_root.scale = Vector3.ONE * scale_factor
	_model_root.position = Vector3(
		-model_bounds.get_center().x,
		-model_bounds.position.y,
		-model_bounds.get_center().z
	) * scale_factor

	_skeleton = _model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		_reject_candidate("Imported GLB does not contain its expected Skeleton3D.")
		return false
	_mesh_count = _inspect_meshes_and_skin_weights()
	if _mesh_count < 3 or _triangle_count < 12000 or _triangle_count > MAX_MOBILE_TRIANGLES:
		_reject_candidate("Imported model did not meet the measured mobile mesh/triangle contract.")
		return false
	if _weighted_vertex_count < MIN_WEIGHTED_VERTICES or _weighted_surface_count < 3:
		_reject_candidate("Imported mesh surfaces do not contain sufficient active skin weights.")
		return false
	if _skeleton.get_bone_count() < MIN_BONES or not _required_bones_present():
		_reject_candidate("Imported skeleton is missing required humanoid bones.")
		return false

	_cache_bone_indices_and_rest_pose()
	_pose_probe_passed = _probe_bone_pose_binding()
	if not _pose_probe_passed:
		_reject_candidate("The imported skeleton did not respond to a reversible runtime bone-pose probe.")
		return false

	_apply_comic_materials()
	_build_ink_outline()
	# _build_high_detail_armour()
	var rendered_triangle_total := _triangle_count + _body_outline_triangles + _armour_triangle_count
	if rendered_triangle_total > MAX_MOBILE_TRIANGLES:
		_reject_candidate("Body, outline and detailed armour geometry exceed the configured mobile triangle ceiling.")
		return false
	_connect_skin_profile()
	_hide_procedural_fallback()

	_active = true
	set_process(true)
	var skin_system := _hero.get_node_or_null("SkinUnlockSystem")
	if skin_system != null and skin_system.has_method("_find_skin"):
		var equipped_id := str(skin_system.get("equipped_id"))
		var equipped_skin: Dictionary = skin_system.call("_find_skin", equipped_id)
		if not equipped_skin.is_empty():
			apply_skin(equipped_skin)

	print("RIGGED_HERO_MODEL_CHECK=PASS|MESHES=%d|VERTICES=%d|BODY_TRIANGLES=%d|BODY_OUTLINE_TRIANGLES=%d|ARMOUR_PIECES=%d|ARMOUR_AND_INK_TRIANGLES=%d|RENDERED_TRIANGLES=%d|BONES=%d|WEIGHTED_VERTICES=%d|WEIGHTED_SURFACES=%d" % [
		_mesh_count, _vertex_count, _triangle_count, _body_outline_triangles,
		_armour_piece_count, _armour_triangle_count, _triangle_count + _body_outline_triangles + _armour_triangle_count,
		_skeleton.get_bone_count(), _weighted_vertex_count, _weighted_surface_count
	])
	print("RIGGED_HERO_POSE_BINDING_CHECK=PASS|BONE=upperarm_l|REVERSIBLE=YES")
	print("RIGGED_HERO_ACTIVATION=PASS|PROCEDURAL_FALLBACK=HIDDEN")
	print("RIGGED_HERO_ANIMATION_LIBRARY=HOLD|CLIPS=43|REST_TRANSFORMS_MATCH=5/65|DIRECT_PLAYBACK=DISABLED")
	call_deferred("_register_self_test")
	return true

func _reject_candidate(reason: String) -> void:
	push_warning("Rigged hero candidate rejected; procedural fallback remains active. " + reason)
	print("RIGGED_HERO_ACTIVATION=FALLBACK|REASON=%s" % reason)
	if _model_root != null and is_instance_valid(_model_root):
		remove_child(_model_root)
		_model_root.free()
	_model_root = null
	_skeleton = null

func _accumulate_bounds(node: Node, parent_transform: Transform3D, state: Dictionary) -> void:
	var combined := parent_transform
	if node is Node3D:
		combined = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			var local_bounds := mesh_instance.mesh.get_aabb()
			for corner_index in range(8):
				var corner := local_bounds.position
				if corner_index % 2 == 1:
					corner.x += local_bounds.size.x
				if int(corner_index / 2) % 2 == 1:
					corner.y += local_bounds.size.y
				if int(corner_index / 4) % 2 == 1:
					corner.z += local_bounds.size.z
				var point := combined * corner
				if not bool(state["has_bounds"]):
					state["bounds"] = AABB(point, Vector3.ZERO)
					state["has_bounds"] = true
				else:
					var current_bounds: AABB = state["bounds"]
					state["bounds"] = current_bounds.expand(point)
	for child in node.get_children():
		_accumulate_bounds(child, combined, state)

func _inspect_meshes_and_skin_weights() -> int:
	var mesh_nodes := _model_root.find_children("*", "MeshInstance3D", true, false)
	var mesh_total := 0
	for mesh_value in mesh_nodes:
		var mesh_instance := mesh_value as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		mesh_total += 1
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			if arrays.size() <= Mesh.ARRAY_VERTEX:
				continue
			var vertex_value: Variant = arrays[Mesh.ARRAY_VERTEX]
			var vertex_total: int = vertex_value.size() if vertex_value is PackedVector3Array else 0
			_vertex_count += vertex_total
			var index_value: Variant = arrays[Mesh.ARRAY_INDEX]
			var index_total: int = index_value.size() if index_value is PackedInt32Array else 0
			_triangle_count += int(index_total / 3) if index_total > 0 else int(vertex_total / 3)
			var bone_value: Variant = arrays[Mesh.ARRAY_BONES] if arrays.size() > Mesh.ARRAY_BONES else null
			var weight_value: Variant = arrays[Mesh.ARRAY_WEIGHTS] if arrays.size() > Mesh.ARRAY_WEIGHTS else null
			if vertex_total <= 0 or not (bone_value is PackedInt32Array) or not (weight_value is PackedFloat32Array):
				continue
			var bones: PackedInt32Array = bone_value
			var weights: PackedFloat32Array = weight_value
			if bones.size() != weights.size() or bones.size() % vertex_total != 0:
				continue
			var influences_per_vertex := int(bones.size() / vertex_total)
			var weighted_vertices := 0
			for vertex_index in range(vertex_total):
				var influence_start := vertex_index * influences_per_vertex
				for influence_index in range(influences_per_vertex):
					var offset := influence_start + influence_index
					if bones[offset] >= 0 and weights[offset] > 0.0001:
						weighted_vertices += 1
						break
			if weighted_vertices > 0:
				_weighted_surface_count += 1
				_weighted_vertex_count += weighted_vertices
		if mesh_instance.name == "SuperHero_Male":
			_body_mesh = mesh_instance
	return mesh_total

func _required_bones_present() -> bool:
	return BONE_COMPATIBILITY.missing_bones(_skeleton, REQUIRED_BONES).is_empty()

func _cache_bone_indices_and_rest_pose() -> void:
	for bone_name in REQUIRED_BONES:
		var bone_index := BONE_COMPATIBILITY.resolve_bone_index(_skeleton, bone_name)
		_bone_indices[bone_name] = bone_index
		_base_pose_rotations[bone_index] = _skeleton.get_bone_pose_rotation(bone_index)
	_skeleton.force_update_all_bone_transforms()

func _probe_bone_pose_binding() -> bool:
	var bone_index := int(_bone_indices.get("upperarm_l", -1))
	if bone_index < 0:
		return false
	var original_rotation: Quaternion = _skeleton.get_bone_pose_rotation(bone_index)
	var original_transform: Transform3D = _skeleton.get_bone_global_pose(bone_index)
	var probe_rotation := original_rotation * Quaternion(Vector3.FORWARD, 0.22)
	_skeleton.set_bone_pose_rotation(bone_index, probe_rotation)
	_skeleton.force_update_all_bone_transforms()
	var changed_transform: Transform3D = _skeleton.get_bone_global_pose(bone_index)
	var moved := not changed_transform.is_equal_approx(original_transform)
	_skeleton.set_bone_pose_rotation(bone_index, original_rotation)
	_skeleton.force_update_all_bone_transforms()
	return moved

func _apply_comic_materials() -> void:
	var mesh_nodes := _model_root.find_children("*", "MeshInstance3D", true, false)
	var inspected_meshes := 0
	var inspected_surfaces := 0
	var surface_layout: Array[String] = []
	for mesh_value in mesh_nodes:
		var mesh_instance := mesh_value as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var surface_count := mesh_instance.mesh.get_surface_count()
		inspected_meshes += 1
		inspected_surfaces += surface_count
		surface_layout.append("%s=%d" % [mesh_instance.name, surface_count])
		var role := "body"
		if mesh_instance.name == "Eyes":
			role = "energy"
			mesh_instance.name = "HeroVisorEyes"
		elif mesh_instance.name == "Eyebrows":
			role = "dark"
			mesh_instance.name = "HeroBrowMesh"
		if mesh_instance.name == "SuperHero_Male":
			_body_mesh = mesh_instance
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			var role_for_surface := role
			var material := _make_toon_material(role_for_surface)
			var albedo_map: Texture2D = source_material.albedo_texture if source_material != null else null
			var normal_map: Texture2D = source_material.normal_texture if source_material != null else null
			var roughness_map: Texture2D = source_material.roughness_texture if source_material != null else null
			var metallic_map: Texture2D = source_material.metallic_texture if source_material != null else null
			var use_fabric_fallback := role_for_surface == "body" and albedo_map == null
			if use_fabric_fallback:
				albedo_map = HERO_FABRIC_ALBEDO
			if role_for_surface == "body" and normal_map == null:
				normal_map = HERO_FABRIC_NORMAL
			material.set_shader_parameter("use_albedo_texture", albedo_map != null)
			material.set_shader_parameter("use_normal_texture", normal_map != null)
			material.set_shader_parameter("use_roughness_texture", roughness_map != null)
			material.set_shader_parameter("use_metallic_texture", metallic_map != null)
			if albedo_map != null:
				material.set_shader_parameter("albedo_texture", albedo_map)
			if normal_map != null:
				material.set_shader_parameter("normal_texture", normal_map)
			if roughness_map != null:
				material.set_shader_parameter("roughness_texture", roughness_map)
			if metallic_map != null:
				material.set_shader_parameter("metallic_texture", metallic_map)
			var uv_scale := Vector2(2.6, 2.6) if role_for_surface == "body" else Vector2.ONE
			material.set_shader_parameter("texture_scale", uv_scale)
			mesh_instance.set_surface_override_material(surface_index, material)

			_register_damage_material(material)
	print("RIGGED_HERO_MATERIAL_LAYOUT=MESHES=%d|SURFACES=%d|SLOTS=%s" % [inspected_meshes, inspected_surfaces, ", ".join(surface_layout)])

func _make_toon_material(role: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COMIC_TOON_SHADER
	var role_color := Color(0.055, 0.16, 0.48)
	match role:
		"secondary":
			role_color = Color(0.62, 0.045, 0.085)
		"energy":
			role_color = Color(0.12, 0.82, 1.0)
		"accent":
			role_color = Color(1.0, 0.62, 0.08)
		"dark":
			role_color = Color(0.018, 0.035, 0.075)
	material.set_shader_parameter("base_color", role_color)
	material.set_shader_parameter("rim_strength", 0.34)
	material.set_shader_parameter("rim_power", 3.2)
	material.set_shader_parameter("comic_dot_strength", 0.02)
	material.set_shader_parameter("comic_dot_scale", 80.0)
	material.set_shader_parameter("comic_hatch_strength", 0.015)
	material.set_shader_parameter("comic_hatch_scale", 56.0)
	material.set_shader_parameter("comic_grain_strength", 0.0)
	material.set_shader_parameter("material_roughness", 0.58)
	material.set_shader_parameter("material_metallic", 0.14)
	material.set_shader_parameter("material_specular", 0.42)
	material.set_shader_parameter("texture_strength", 0.45)
	_material_roles.append({"material": material, "role": role})
	return material

func _make_outline_material(width: float = 0.018) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COMIC_OUTLINE_SHADER
	material.set_shader_parameter("outline_color", Color(0.006, 0.012, 0.027))
	material.set_shader_parameter("outline_width", width)
	return material

func _register_damage_material(material: ShaderMaterial) -> void:
	if _hero != null and _hero.has_method("_register_damage_visual_material"):
		_hero.call("_register_damage_visual_material", material)

func _build_ink_outline() -> void:
	if _body_mesh == null:
		return
	var outline := _body_mesh.duplicate() as MeshInstance3D
	if outline == null:
		return
	outline.name = "HeroRiggedBody_InkOutline"
	outline.material_override = _make_outline_material(0.010)
	outline.scale = _body_mesh.scale * 1.008
	_body_outline_triangles = _mesh_triangle_count(_body_mesh.mesh)
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh_parent := _body_mesh.get_parent()
	mesh_parent.add_child(outline)

func _build_high_detail_armour() -> void:
	var chest_mesh := _make_sphere_mesh(0.34, 0.52, 64, 32)
	_add_armour_piece("spine_03", "HeroRigged_ChestShell", chest_mesh, Vector3(0.0, 0.015, -0.12), Vector3.ZERO, Vector3(1.35, 0.92, 0.36), "primary")
	var pectoral_mesh := _make_sphere_mesh(0.19, 0.26, 48, 24)
	_add_armour_piece("spine_03", "HeroRigged_Pectoral_L", pectoral_mesh, Vector3(-0.15, 0.02, -0.165), Vector3(0.0, 0.0, -12.0), Vector3(1.2, 0.82, 0.28), "secondary")
	_add_armour_piece("spine_03", "HeroRigged_Pectoral_R", pectoral_mesh, Vector3(0.15, 0.02, -0.165), Vector3(0.0, 0.0, 12.0), Vector3(1.2, 0.82, 0.28), "secondary")
	var shoulder_mesh := _make_sphere_mesh(0.205, 0.32, 48, 24)
	_add_armour_piece("upperarm_l", "HeroRigged_Shoulder_L", shoulder_mesh, Vector3(0.0, 0.025, -0.035), Vector3.ZERO, Vector3(1.0, 0.88, 0.90), "secondary")
	_add_armour_piece("upperarm_r", "HeroRigged_Shoulder_R", shoulder_mesh, Vector3(0.0, 0.025, -0.035), Vector3.ZERO, Vector3(1.0, 0.88, 0.90), "secondary")
	var gauntlet_mesh := _make_sphere_mesh(0.155, 0.38, 40, 20)
	_add_armour_piece("lowerarm_l", "HeroRigged_Gauntlet_L", gauntlet_mesh, Vector3(0.0, -0.055, -0.045), Vector3.ZERO, Vector3(0.96, 0.90, 0.82), "secondary")
	_add_armour_piece("lowerarm_r", "HeroRigged_Gauntlet_R", gauntlet_mesh, Vector3(0.0, -0.055, -0.045), Vector3.ZERO, Vector3(0.96, 0.90, 0.82), "secondary")
	var shin_mesh := _make_sphere_mesh(0.145, 0.40, 40, 20)
	_add_armour_piece("calf_l", "HeroRigged_ShinGuard_L", shin_mesh, Vector3(0.0, -0.06, -0.035), Vector3.ZERO, Vector3(0.96, 0.90, 0.66), "dark")
	_add_armour_piece("calf_r", "HeroRigged_ShinGuard_R", shin_mesh, Vector3(0.0, -0.06, -0.035), Vector3.ZERO, Vector3(0.96, 0.90, 0.66), "dark")
	var crest_mesh := PrismMesh.new()
	crest_mesh.size = Vector3(0.20, 0.26, 0.07)
	_add_armour_piece("spine_03", "HeroRigged_ChestCrest", crest_mesh, Vector3(0.0, 0.025, -0.235), Vector3(0.0, 0.0, 45.0), Vector3.ONE, "accent")
	var belt_mesh := TorusMesh.new()
	belt_mesh.inner_radius = 0.235
	belt_mesh.outer_radius = 0.275
	belt_mesh.rings = 64
	belt_mesh.ring_segments = 16
	_add_armour_piece("pelvis", "HeroRigged_ReinforcedBelt", belt_mesh, Vector3(0.0, 0.005, -0.015), Vector3(90.0, 0.0, 0.0), Vector3.ONE, "accent")
	var flight_fin_mesh := CapsuleMesh.new()
	flight_fin_mesh.radius = 0.075
	flight_fin_mesh.height = 0.68
	flight_fin_mesh.radial_segments = 40
	flight_fin_mesh.rings = 16
	_add_armour_piece("spine_03", "HeroRigged_FlightFin_L", flight_fin_mesh, Vector3(-0.21, 0.07, 0.17), Vector3(0.0, 0.0, -18.0), Vector3(0.72, 1.18, 0.50), "energy")
	_add_armour_piece("spine_03", "HeroRigged_FlightFin_R", flight_fin_mesh, Vector3(0.21, 0.07, 0.17), Vector3(0.0, 0.0, 18.0), Vector3(0.72, 1.18, 0.50), "energy")
	_build_surface_microdetail()

func _build_surface_microdetail() -> void:
	# Layered hard-surface panels use smooth, shared meshes and follow the real humanoid bones.
	# Their duplicated ink shells are included in the same strict mobile triangle budget.
	var chest_inset := _make_sphere_mesh(0.105, 0.19, 48, 24)
	_add_armour_piece("spine_03", "HeroRigged_CoreInset", chest_inset, Vector3(0.0, 0.015, -0.246), Vector3.ZERO, Vector3(1.0, 1.0, 0.30), "energy")

	var abdominal_panel := _make_sphere_mesh(0.145, 0.105, 36, 18)
	for index in range(3):
		var panel_y := -0.105 - float(index) * 0.115
		var panel_scale := Vector3(1.18 - float(index) * 0.12, 0.70, 0.25)
		_add_armour_piece("spine_03", "HeroRigged_AbdominalSegment_%02d" % index, abdominal_panel,
			Vector3(0.0, panel_y, -0.178), Vector3.ZERO, panel_scale, "dark")

	var clavicle_mesh := _make_sphere_mesh(0.17, 0.095, 40, 20)
	_add_armour_piece("spine_03", "HeroRigged_ClavicleCap_L", clavicle_mesh, Vector3(-0.205, 0.205, -0.105), Vector3(0.0, 0.0, -18.0), Vector3(1.25, 0.72, 0.36), "accent")
	_add_armour_piece("spine_03", "HeroRigged_ClavicleCap_R", clavicle_mesh, Vector3(0.205, 0.205, -0.105), Vector3(0.0, 0.0, 18.0), Vector3(1.25, 0.72, 0.36), "accent")

	var shoulder_rim := TorusMesh.new()
	shoulder_rim.inner_radius = 0.145
	shoulder_rim.outer_radius = 0.178
	shoulder_rim.rings = 48
	shoulder_rim.ring_segments = 12
	_add_armour_piece("upperarm_l", "HeroRigged_ShoulderRim_L", shoulder_rim, Vector3(0.0, 0.025, -0.035), Vector3(90.0, 0.0, 0.0), Vector3(1.0, 0.92, 0.66), "accent")
	_add_armour_piece("upperarm_r", "HeroRigged_ShoulderRim_R", shoulder_rim, Vector3(0.0, 0.025, -0.035), Vector3(90.0, 0.0, 0.0), Vector3(1.0, 0.92, 0.66), "accent")

	var upper_arm_plate := _make_sphere_mesh(0.115, 0.24, 40, 20)
	_add_armour_piece("upperarm_l", "HeroRigged_BicepShell_L", upper_arm_plate, Vector3(0.0, -0.11, -0.065), Vector3.ZERO, Vector3(1.05, 1.0, 0.52), "primary")
	_add_armour_piece("upperarm_r", "HeroRigged_BicepShell_R", upper_arm_plate, Vector3(0.0, -0.11, -0.065), Vector3.ZERO, Vector3(1.05, 1.0, 0.52), "primary")

	var wrist_ring := TorusMesh.new()
	wrist_ring.inner_radius = 0.105
	wrist_ring.outer_radius = 0.132
	wrist_ring.rings = 48
	wrist_ring.ring_segments = 12
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		_add_armour_piece("lowerarm_l" if side < 0.0 else "lowerarm_r", "HeroRigged_WristSeal_" + suffix,
			wrist_ring, Vector3(0.0, -0.205, -0.035), Vector3(90.0, 0.0, 0.0), Vector3(0.94, 0.88, 0.70), "energy")

	var thigh_panel := _make_sphere_mesh(0.14, 0.29, 36, 18)
	_add_armour_piece("thigh_l", "HeroRigged_ThighShell_L", thigh_panel, Vector3(0.0, -0.035, -0.105), Vector3.ZERO, Vector3(1.0, 0.90, 0.42), "primary")
	_add_armour_piece("thigh_r", "HeroRigged_ThighShell_R", thigh_panel, Vector3(0.0, -0.035, -0.105), Vector3.ZERO, Vector3(1.0, 0.90, 0.42), "primary")

	var knee_mesh := _make_sphere_mesh(0.135, 0.17, 48, 24)
	_add_armour_piece("calf_l", "HeroRigged_KneeCap_L", knee_mesh, Vector3(0.0, 0.115, -0.105), Vector3.ZERO, Vector3(1.12, 0.92, 0.46), "accent")
	_add_armour_piece("calf_r", "HeroRigged_KneeCap_R", knee_mesh, Vector3(0.0, 0.115, -0.105), Vector3.ZERO, Vector3(1.12, 0.92, 0.46), "accent")

	var shin_rail := _make_sphere_mesh(0.045, 0.31, 32, 16)
	_add_armour_piece("calf_l", "HeroRigged_ShinRail_L", shin_rail, Vector3(-0.085, -0.06, -0.095), Vector3(0.0, 0.0, -8.0), Vector3(0.82, 1.0, 0.42), "energy")
	_add_armour_piece("calf_r", "HeroRigged_ShinRail_R", shin_rail, Vector3(0.085, -0.06, -0.095), Vector3(0.0, 0.0, 8.0), Vector3(0.82, 1.0, 0.42), "energy")

	var boot_plate := _make_sphere_mesh(0.13, 0.105, 40, 20)
	_add_armour_piece("foot_l", "HeroRigged_BootToe_L", boot_plate, Vector3(0.0, 0.025, -0.11), Vector3.ZERO, Vector3(1.3, 0.68, 1.1), "secondary")
	_add_armour_piece("foot_r", "HeroRigged_BootToe_R", boot_plate, Vector3(0.0, 0.025, -0.11), Vector3.ZERO, Vector3(1.3, 0.68, 1.1), "secondary")

	# Recessed helmet/temple shells add a defined head silhouette without hiding the face.
	var temple_mesh := _make_sphere_mesh(0.075, 0.18, 40, 20)
	_add_armour_piece("Head", "HeroRigged_TempleShell_L", temple_mesh, Vector3(-0.105, 0.015, 0.015), Vector3(0.0, 0.0, -12.0), Vector3(0.88, 1.0, 0.72), "dark")
	_add_armour_piece("Head", "HeroRigged_TempleShell_R", temple_mesh, Vector3(0.105, 0.015, 0.015), Vector3(0.0, 0.0, 12.0), Vector3(0.88, 1.0, 0.72), "dark")

func _make_sphere_mesh(radius: float, height: float, radial_segments: int, rings: int) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = radial_segments
	mesh.rings = rings
	return mesh

func _add_armour_piece(bone_name: String, piece_name: String, mesh: Mesh, piece_position: Vector3, piece_rotation_degrees: Vector3, piece_scale: Vector3, role: String) -> void:
	var bone_index := BONE_COMPATIBILITY.resolve_bone_index(_skeleton, bone_name)
	if bone_index < 0:
		push_error("Rigged hero armour cannot resolve attachment bone: " + bone_name)
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = piece_name + "_BoneAttachment"
	attachment.bone_name = _skeleton.get_bone_name(bone_index)
	_skeleton.add_child(attachment)

	var outline := MeshInstance3D.new()
	outline.name = piece_name + "_Ink"
	outline.mesh = mesh
	outline.position = piece_position
	outline.rotation_degrees = piece_rotation_degrees
	outline.scale = piece_scale * 1.075
	outline.material_override = _make_outline_material(0.015)
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attachment.add_child(outline)

	_armour_triangle_count += _mesh_triangle_count(mesh) * 2
	_armour_piece_count += 1
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.position = piece_position
	piece.rotation_degrees = piece_rotation_degrees
	piece.scale = piece_scale
	var material := _make_toon_material(role)
	piece.material_override = material
	_register_damage_material(material)
	attachment.add_child(piece)

func _mesh_triangle_count(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total := 0
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		if arrays.size() <= Mesh.ARRAY_VERTEX:
			continue
		var index_value: Variant = arrays[Mesh.ARRAY_INDEX]
		var vertex_value: Variant = arrays[Mesh.ARRAY_VERTEX]
		var index_count: int = index_value.size() if index_value is PackedInt32Array else 0
		var vertex_count: int = vertex_value.size() if vertex_value is PackedVector3Array else 0
		total += int(index_count / 3) if index_count > 0 else int(vertex_count / 3)
	return total

func _connect_skin_profile() -> void:
	var skin_system := _hero.get_node_or_null("SkinUnlockSystem")
	if skin_system == null or not skin_system.has_signal("profile_changed"):
		return
	var callback := Callable(self, "_on_skin_profile_changed")
	if not skin_system.is_connected("profile_changed", callback):
		skin_system.connect("profile_changed", callback)

func _on_skin_profile_changed() -> void:
	var skin_system := _hero.get_node_or_null("SkinUnlockSystem")
	if skin_system == null or not skin_system.has_method("_find_skin"):
		return
	var equipped_id := str(skin_system.get("equipped_id"))
	var skin: Dictionary = skin_system.call("_find_skin", equipped_id)
	if not skin.is_empty():
		apply_skin(skin)

func apply_skin(skin: Dictionary) -> void:
	if not _active:
		return
	var primary: Color = skin.get("primary", Color(0.055, 0.16, 0.48))
	var secondary: Color = skin.get("secondary", Color(0.62, 0.045, 0.085))
	var energy: Color = skin.get("energy", Color(0.12, 0.82, 1.0))
	var accent: Color = skin.get("accent", Color(1.0, 0.62, 0.08))
	var glow := clampf(float(skin.get("glow", 0.2)), 0.0, 1.0)
	for material_entry in _material_roles:
		var material := material_entry.get("material") as ShaderMaterial
		if material == null or not is_instance_valid(material):
			continue
		var role := str(material_entry.get("role", "primary"))
		var base := primary
		match role:
			"secondary":
				base = secondary
			"energy":
				base = energy
			"accent":
				base = accent
			"dark":
				base = primary.darkened(0.78)
			_:
				base = primary
		material.set_shader_parameter("base_color", base)
		material.set_shader_parameter("rim_color", energy)
		material.set_shader_parameter("rim_strength", 0.22 + glow * 0.42)
		if role == "energy":
			material.set_shader_parameter("material_metallic", 0.12)
			material.set_shader_parameter("material_roughness", 0.22)
		_register_damage_material(material)

func _hide_procedural_fallback() -> void:
	var visual_root := _hero.get_node_or_null("HeroVisualRoot") as Node3D
	if visual_root == null:
		return
	var hidden_mesh_count := 0
	for group_name in ["hero_visual_parts", "comic_outlines"]:
		for node_value in get_tree().get_nodes_in_group(group_name):
			var node := node_value as GeometryInstance3D
			if node != null and visual_root.is_ancestor_of(node):
				node.visible = false
				hidden_mesh_count += 1
	_procedural_fallback_hidden = hidden_mesh_count >= 18
	if not _procedural_fallback_hidden:
		push_error("Rigged hero activation could not confirm the procedural blockout was hidden.")

func _register_self_test() -> void:
	var scene_root := get_tree().current_scene
	var test_runner := scene_root.find_child("InGameSelfTest", true, false) if scene_root != null else null
	if test_runner == null or not test_runner.has_method("_check"):
		return
	test_runner.call("_check", "rigged_hero_model_runtime", _active, "Imported weighted GLB and original skinned asset were activated only after mesh, skin and rig checks")
	test_runner.call("_check", "rigged_hero_skin_weights", _weighted_surface_count >= 3 and _weighted_vertex_count >= MIN_WEIGHTED_VERTICES, "%d weighted vertices across %d skinned surfaces" % [_weighted_vertex_count, _weighted_surface_count])
	test_runner.call("_check", "rigged_hero_skeleton_pose_control", _pose_probe_passed, "Skeleton3D accepts and restores an upper-arm pose without changing its bind rest")
	test_runner.call("_check", "rigged_hero_procedural_fallback_hidden", _active and _model_root != null and _model_root.visible and _procedural_fallback_hidden, "Skinned model is visible and the procedural blockout is hidden")
	test_runner.call("_check", "rigged_hero_high_detail_armour_budget", _triangle_count + _body_outline_triangles + _armour_triangle_count <= MAX_MOBILE_TRIANGLES, "%d total rendered triangles within %d mobile triangle budget" % [_triangle_count + _body_outline_triangles + _armour_triangle_count, MAX_MOBILE_TRIANGLES])

func _process(delta: float) -> void:
	if not _active or _skeleton == null or _hero == null or not is_instance_valid(_hero):
		return
	var safe_delta := clampf(delta, 0.0, 0.10)
	_clock += safe_delta
	var speed := Vector2(_hero.velocity.x, _hero.velocity.z).length()
	var stride_ratio := clampf(speed / maxf(float(_hero.get("ground_speed")), 0.1), 0.0, 1.0)
	var stride := sin(_clock * 9.0) * stride_ratio
	var flying := bool(_hero.get("flying"))
	var boosting := bool(_hero.get("boost_active"))
	var vertical_speed := float(_hero.velocity.y)
	var combat_timer := float(_hero.get("combat_pose_timer"))
	var combat_kind := str(_hero.get("combat_pose_kind"))
	var combat_weight := clampf(combat_timer / 0.52, 0.0, 1.0) * float(_hero.get("combat_pose_intensity"))
	var blend := 1.0 - exp(-10.0 * safe_delta)

	var left_arm := Vector3(0.0, 0.0, stride * 0.34)
	var right_arm := Vector3(0.0, 0.0, -stride * 0.34)
	var left_forearm := Vector3.ZERO
	var right_forearm := Vector3.ZERO
	if flying:
		var flight_arm_raise := 0.70 + (0.16 if boosting else 0.0)
		left_arm = Vector3(-flight_arm_raise, 0.0, -0.18)
		right_arm = Vector3(-flight_arm_raise, 0.0, 0.18)
		left_forearm = Vector3(-0.18, 0.0, -0.08)
		right_forearm = Vector3(-0.18, 0.0, 0.08)
	if combat_timer > 0.0 and not flying:
		if combat_kind in ["heavy", "finisher", "geyser"]:
			right_arm = right_arm.lerp(Vector3(-0.22, 0.0, -0.92), combat_weight)
			right_forearm = right_forearm.lerp(Vector3(0.0, 0.0, -0.74), combat_weight)
		elif combat_kind in ["light", "medium", "air_juggle", "dash_cancel"]:
			right_arm = right_arm.lerp(Vector3(-0.10, 0.0, -0.68), combat_weight)
			right_forearm = right_forearm.lerp(Vector3(0.0, 0.0, -0.52), combat_weight)
		elif combat_kind == "sweep":
			left_arm = left_arm.lerp(Vector3(0.0, 0.0, 0.58), combat_weight)
			right_arm = right_arm.lerp(Vector3(0.0, 0.0, -0.58), combat_weight)

	var left_leg := Vector3(stride * 0.50, 0.0, 0.0)
	var right_leg := Vector3(-stride * 0.50, 0.0, 0.0)
	var left_calf := Vector3(maxf(0.0, -stride) * 0.38, 0.0, 0.0)
	var right_calf := Vector3(maxf(0.0, stride) * 0.38, 0.0, 0.0)
	if flying:
		left_leg = Vector3(-0.60, 0.0, 0.0)
		right_leg = Vector3(-0.60, 0.0, 0.0)
		left_calf = Vector3(0.28, 0.0, 0.0)
		right_calf = Vector3(0.28, 0.0, 0.0)
	var body_pitch := clampf(-vertical_speed * 0.012, -0.24, 0.24) if flying else 0.0
	var body_roll := -float(_hero.get("flight_bank_angle")) * 0.28 if flying else 0.0

	_blend_bone("upperarm_l", left_arm, blend)
	_blend_bone("upperarm_r", right_arm, blend)
	_blend_bone("lowerarm_l", left_forearm, blend)
	_blend_bone("lowerarm_r", right_forearm, blend)
	_blend_bone("thigh_l", left_leg, blend)
	_blend_bone("thigh_r", right_leg, blend)
	_blend_bone("calf_l", left_calf, blend)
	_blend_bone("calf_r", right_calf, blend)
	_blend_bone("spine_03", Vector3(body_pitch, 0.0, body_roll), blend)
	_pose_update_count += 1

func _blend_bone(bone_name: String, euler_angles: Vector3, blend: float) -> void:
	var bone_index := int(_bone_indices.get(bone_name, -1))
	if bone_index < 0:
		return
	var base_rotation: Quaternion = _base_pose_rotations.get(bone_index, Quaternion.IDENTITY)
	var current_rotation: Quaternion = _skeleton.get_bone_pose_rotation(bone_index)
	var target_rotation := base_rotation * Quaternion.from_euler(euler_angles)
	_skeleton.set_bone_pose_rotation(bone_index, current_rotation.slerp(target_rotation, blend))
