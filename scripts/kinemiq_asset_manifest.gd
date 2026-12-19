extends RefCounted
## Checks whether the curated KinemIQ starter files are present in the project.

const REQUIRED_CLIPS := [
	"Punch_jab_left_2.glb",
	"Punch_cross_right_2.glb",
	"Punch_hook_right_2.glb",
	"Hit_to_the_head.glb",
	"Hit_to_the_chest.glb",
	"Hit_knockback.glb",
	"Dodge_roll.glb",
	"Jump_take_off.glb",
	"Jump_in_the_air.glb",
	"Jump_landing.glb",
	"Run_sprint.glb",
	"Run_jog_forwards.glb"
]

static func inspect_folder(folder: String = "res://assets/animations/kinemiq/source_pack/") -> Dictionary:
	var names: Array[String] = []
	var entry: String = ""
	var dir := DirAccess.open(folder)
	if dir != null:
		dir.list_dir_begin()
		entry = dir.get_next()
		while entry != "":
			if not dir.current_is_dir():
				names.append(entry)
			entry = dir.get_next()
		dir.list_dir_end()
	var glb_dir := DirAccess.open(folder.path_join("GLB"))
	if glb_dir != null:
		glb_dir.list_dir_begin()
		entry = glb_dir.get_next()
		while entry != "":
			if not glb_dir.current_is_dir():
				names.append(entry)
			entry = glb_dir.get_next()
		glb_dir.list_dir_end()
	return evaluate_names(names)

static func evaluate_names(names: Array) -> Dictionary:
	var missing: Array[String] = []
	for required in REQUIRED_CLIPS:
		if not names.has(required):
			missing.append(required)
	var has_mannequin := names.has("KinemIQ_Mannequin.glb")
	return {
		"mannequin_present": has_mannequin,
		"required_clip_count": REQUIRED_CLIPS.size(),
		"clips_present": REQUIRED_CLIPS.size() - missing.size(),
		"missing_clips": missing,
		"all_clips_present": missing.is_empty(),
		"pack_ready": has_mannequin and missing.is_empty()
	}
