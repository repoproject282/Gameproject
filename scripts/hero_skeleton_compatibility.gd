extends RefCounted
class_name HeroSkeletonCompatibility
## Maps the project's stable semantic bone names onto supported imported humanoid rigs.
## Canonical Quaternius names remain first so the existing production rig is unchanged.

const BONE_ALIASES := {
	"root": ["root", "Root", "Hips"],
	"pelvis": ["pelvis", "Pelvis", "Hips"],
	"spine_03": ["spine_03", "Spine2"],
	"neck_01": ["neck_01", "Neck"],
	"Head": ["Head", "head"],
	"clavicle_l": ["clavicle_l", "LeftShoulder"],
	"upperarm_l": ["upperarm_l", "LeftArm"],
	"lowerarm_l": ["lowerarm_l", "LeftForeArm"],
	"hand_l": ["hand_l", "LeftHand"],
	"clavicle_r": ["clavicle_r", "RightShoulder"],
	"upperarm_r": ["upperarm_r", "RightArm"],
	"lowerarm_r": ["lowerarm_r", "RightForeArm"],
	"hand_r": ["hand_r", "RightHand"],
	"thigh_l": ["thigh_l", "LeftUpLeg"],
	"calf_l": ["calf_l", "LeftLeg"],
	"foot_l": ["foot_l", "LeftFoot"],
	"thigh_r": ["thigh_r", "RightUpLeg"],
	"calf_r": ["calf_r", "RightLeg"],
	"foot_r": ["foot_r", "RightFoot"]
}

static func resolve_bone_index(skeleton: Skeleton3D, semantic_name: String) -> int:
	if skeleton == null or not is_instance_valid(skeleton):
		return -1
	var candidates: Array = BONE_ALIASES.get(semantic_name, [semantic_name])
	for candidate in candidates:
		var index := skeleton.find_bone(str(candidate))
		if index >= 0:
			return index
	return -1

static func resolve_bone_name(skeleton: Skeleton3D, semantic_name: String) -> String:
	var index := resolve_bone_index(skeleton, semantic_name)
	return skeleton.get_bone_name(index) if index >= 0 else ""

static func missing_bones(skeleton: Skeleton3D, semantic_names: Array[String]) -> Array[String]:
	var missing: Array[String] = []
	for semantic_name in semantic_names:
		if resolve_bone_index(skeleton, semantic_name) < 0:
			missing.append(semantic_name)
	return missing
