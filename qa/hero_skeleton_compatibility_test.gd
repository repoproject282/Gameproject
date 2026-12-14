extends SceneTree

const Compatibility = preload("res://scripts/hero_skeleton_compatibility.gd")
const REQUIRED_SEMANTIC_BONES: Array[String] = [
	"root", "pelvis", "spine_03", "neck_01", "Head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var mixamo := Skeleton3D.new()
	for bone_name in [
		"Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
		"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
		"RightShoulder", "RightArm", "RightForeArm", "RightHand",
		"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"
	]:
		mixamo.add_bone(bone_name)
	failures += _expect(Compatibility.missing_bones(mixamo, REQUIRED_SEMANTIC_BONES).is_empty(), "Mixamo-style aliases must resolve every gameplay semantic bone.")
	failures += _expect(Compatibility.resolve_bone_name(mixamo, "root") == "Hips", "The root alias must resolve to Hips without inventing a second root joint.")
	failures += _expect(Compatibility.resolve_bone_name(mixamo, "pelvis") == "Hips", "The pelvis alias must resolve to Hips.")
	failures += _expect(Compatibility.resolve_bone_name(mixamo, "spine_03") == "Spine2", "Upper torso must resolve to Spine2.")
	failures += _expect(Compatibility.resolve_bone_name(mixamo, "upperarm_l") == "LeftArm", "Left upper arm must resolve to LeftArm.")
	failures += _expect(Compatibility.resolve_bone_name(mixamo, "calf_r") == "RightLeg", "Right calf must resolve to RightLeg.")
	mixamo.free()

	var canonical := Skeleton3D.new()
	for bone_name in REQUIRED_SEMANTIC_BONES:
		if bone_name != "root":
			canonical.add_bone(bone_name)
	canonical.add_bone("root")
	failures += _expect(Compatibility.missing_bones(canonical, REQUIRED_SEMANTIC_BONES).is_empty(), "Existing canonical project bone names must remain compatible.")
	canonical.free()

	var candidate_path := "res://assets/characters/qa_candidate/Invincible_Hero.glb"
	if not ResourceLoader.exists(candidate_path):
		failures += _expect(false, "Candidate GLB must be imported before candidate compatibility QA runs.")
	else:
		var packed := load(candidate_path) as PackedScene
		failures += _expect(packed != null, "Imported candidate must load as a PackedScene.")
		if packed != null:
			var instance := packed.instantiate()
			root.add_child(instance)
			var skeletons := instance.find_children("*", "Skeleton3D", true, false)
			var meshes := instance.find_children("*", "MeshInstance3D", true, false)
			var players := instance.find_children("*", "AnimationPlayer", true, false)
			failures += _expect(not skeletons.is_empty(), "Candidate must contain an imported Skeleton3D.")
			if not skeletons.is_empty():
				var skeleton := skeletons[0] as Skeleton3D
				var missing := Compatibility.missing_bones(skeleton, REQUIRED_SEMANTIC_BONES)
				failures += _expect(missing.is_empty(), "Candidate semantic bone map must be complete; missing: %s" % str(missing))
				failures += _expect(skeleton.get_bone_count() >= 60, "Candidate must retain the detailed humanoid skeleton.")
			var surface_count := 0
			var triangle_count := 0
			var weighted_surface_count := 0
			for mesh_value in meshes:
				var mesh_instance := mesh_value as MeshInstance3D
				if mesh_instance == null or mesh_instance.mesh == null:
					continue
				for surface_index in range(mesh_instance.mesh.get_surface_count()):
					surface_count += 1
					var arrays := mesh_instance.mesh.surface_get_arrays(surface_index)
					var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
					triangle_count += int(indices.size() / 3) if not indices.is_empty() else int(vertices.size() / 3)
					var bone_value: Variant = arrays[Mesh.ARRAY_BONES]
					var weight_value: Variant = arrays[Mesh.ARRAY_WEIGHTS]
					if bone_value is PackedInt32Array and weight_value is PackedFloat32Array:
						var bones: PackedInt32Array = bone_value
						var weights: PackedFloat32Array = weight_value
						if not bones.is_empty() and bones.size() == weights.size():
							weighted_surface_count += 1
			failures += _expect(surface_count >= 3, "Candidate should preserve multiple material surfaces.")
			failures += _expect(triangle_count >= 12000 and triangle_count <= 180000, "Candidate base mesh must remain within the current mobile intake ceiling; got %d triangles." % triangle_count)
			failures += _expect(weighted_surface_count == surface_count, "Every candidate surface must retain skin-weight arrays.")
			var clip_count := 0
			for player_value in players:
				var player := player_value as AnimationPlayer
				if player != null:
					clip_count += player.get_animation_list().size()
			failures += _expect(clip_count >= 20, "Candidate must include its expected animation library; found %d clips." % clip_count)
			print("HERO_CANDIDATE_RIG_QA|MESH_NODES=%d|SURFACES=%d|TRIANGLES=%d|WEIGHTED_SURFACES=%d|BONES=%d|CLIPS=%d" % [meshes.size(), surface_count, triangle_count, weighted_surface_count, (skeletons[0] as Skeleton3D).get_bone_count() if not skeletons.is_empty() else 0, clip_count])
			instance.free()

	if failures == 0:
		print("HERO_SKELETON_COMPATIBILITY_QA: PASS")
	else:
		push_error("HERO_SKELETON_COMPATIBILITY_QA: FAIL (%d assertions)" % failures)
	quit(failures)

func _expect(condition: bool, message: String) -> int:
	if condition:
		return 0
	push_error(message)
	return 1
