extends SceneTree
const Audit = preload("res://scripts/model_asset_audit.gd")
const CharacterAudit = preload("res://src/qa/character_asset_clip_qa.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var compatible_animation := {
		"loaded": true, "fully_compatible": true, "character_bones": 65,
		"shared_bones": 65, "parent_matches": 65, "rest_transform_matches": 65,
		"animation_clip_count": 43, "bone_track_count": 130, "resolved_bone_track_count": 130
	}
	failures += _expect(CharacterAudit.is_animation_compatibility_proven(compatible_animation), "A fully matched skeleton with resolved animation tracks should pass compatibility.")
	var incompatible_animation := compatible_animation.duplicate()
	incompatible_animation["rest_transform_matches"] = 5
	failures += _expect(not CharacterAudit.is_animation_compatibility_proven(incompatible_animation), "Rest-pose mismatch must block direct animation integration.")
	incompatible_animation = compatible_animation.duplicate()
	incompatible_animation["parent_matches"] = 64
	failures += _expect(not CharacterAudit.is_animation_compatibility_proven(incompatible_animation), "Hierarchy mismatch must block direct animation integration.")
	incompatible_animation = compatible_animation.duplicate()
	incompatible_animation["resolved_bone_track_count"] = 0
	failures += _expect(not CharacterAudit.is_animation_compatibility_proven(incompatible_animation), "Unresolved bone tracks must block direct animation integration.")
	incompatible_animation = compatible_animation.duplicate()
	incompatible_animation["fully_compatible"] = false
	failures += _expect(not CharacterAudit.is_animation_compatibility_proven(incompatible_animation), "An unproven compatibility report must never pass integration.")
	var empty := Audit.inspect_model(null)
	failures += _expect(not empty.detail_pass and not empty.rigged and not empty.skinned, "Null input should fail intake.")
	var root := Node3D.new()
	var mesh_node := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	for i in range(120000):
		vertices.append(Vector3(float(i % 3), float((i / 3) % 3), 0.0))
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in range(vertices.size()):
		bones.append_array(PackedInt32Array([0, 0, 0, 0]))
		weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh_node.mesh = mesh
	root.add_child(mesh_node)
	var profile := Audit.inspect_model(root)
	failures += _expect(profile.triangles == 40000, "Unindexed triangle count should use vertex count.")
	failures += _expect(profile.detail_pass, "40k triangle intake threshold should pass.")
	failures += _expect(not profile.mobile_warning, "Under warning threshold should remain clear.")
	var indexed := ArrayMesh.new()
	var indexed_arrays: Array = []
	indexed_arrays.resize(Mesh.ARRAY_MAX)
	indexed_arrays[Mesh.ARRAY_VERTEX] = vertices
	indexed_arrays[Mesh.ARRAY_BONES] = bones
	indexed_arrays[Mesh.ARRAY_WEIGHTS] = weights
	var indices := PackedInt32Array()
	for i in range(450003):
		indices.append(i % vertices.size())
	indexed_arrays[Mesh.ARRAY_INDEX] = indices
	indexed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, indexed_arrays)
	mesh_node.mesh = indexed
	profile = Audit.inspect_model(root)
	failures += _expect(profile.triangles == 150001, "Indexed triangle count should use index count.")
	failures += _expect(profile.mobile_warning, "Above 150k should raise mobile warning.")
	var skeleton := Skeleton3D.new()
	skeleton.add_bone("root")
	root.add_child(skeleton)
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	library.add_animation("idle", Animation.new())
	player.add_animation_library("", library)
	root.add_child(player)
	profile = Audit.inspect_model(root)
	failures += _expect(profile.rigged and profile.animated, "Non-empty skeleton and animation should be detected.")
	failures += _expect(profile.skinned and profile.skinned_vertex_count == vertices.size(), "Normalized bone weights should be detected.")
	failures += _expect(profile.ready_for_character_integration, "Skinned mesh, valid bone indices and animation should pass intake.")
	var unskinned := ArrayMesh.new()
	var unskinned_arrays: Array = []
	unskinned_arrays.resize(Mesh.ARRAY_MAX)
	unskinned_arrays[Mesh.ARRAY_VERTEX] = vertices
	unskinned.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, unskinned_arrays)
	mesh_node.mesh = unskinned
	profile = Audit.inspect_model(root)
	failures += _expect(not profile.skinned and not profile.ready_for_character_integration, "An unskinned mesh must not pass integration intake.")
	root.free()
	if failures == 0:
		print("MODEL_ASSET_AUDIT_QA: PASS (15 checks)")
	else:
		push_error("MODEL_ASSET_AUDIT_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _expect(condition: bool, message: String) -> int:
	if condition:
		return 0
	push_error(message)
	return 1
