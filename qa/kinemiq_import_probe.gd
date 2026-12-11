extends SceneTree
## Runtime probe for imported KinemIQ GLBs. Reports scene structure without modifying project assets.
const BASE := "res://assets/animations/kinemiq/source_pack/"
const CLIPS := [
	"GLB/Punch_jab_left_2.glb",
	"GLB/Punch_cross_right_2.glb",
	"GLB/Punch_hook_right_2.glb",
	"GLB/Hit_to_the_head.glb",
	"GLB/Hit_to_the_chest.glb",
	"GLB/Hit_knockback.glb",
	"GLB/Dodge_roll.glb",
	"GLB/Jump_take_off.glb",
	"GLB/Jump_in_the_air.glb",
	"GLB/Jump_landing.glb",
	"GLB/Run_jog_forwards.glb",
	"GLB/Run_sprint.glb"
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var mannequin := _load_scene(BASE + "KinemIQ_Mannequin.glb")
	if mannequin == null:
		push_error("KINEMIQ_PROBE: mannequin import missing or invalid")
		quit(1)
		return
	var mannequin_player := _find_player(mannequin)
	var mannequin_skeleton := _find_skeleton(mannequin)
	print("MANNEQUIN skeleton=", mannequin_skeleton != null, " animation_player=", mannequin_player != null)
	if mannequin_skeleton != null:
		print("MANNEQUIN bone_count=", mannequin_skeleton.get_bone_count())
	if mannequin_player != null:
		print("MANNEQUIN clips=", mannequin_player.get_animation_list())
	var missing := 0
	for clip_path in CLIPS:
		var clip_scene := _load_scene(BASE + clip_path)
		if clip_scene == null:
			missing += 1
			print("MISSING ", clip_path)
			continue
		var player := _find_player(clip_scene)
		if player == null or player.get_animation_list().is_empty():
			missing += 1
			print("NO_ANIMATION_PLAYER ", clip_path)
		else:
			for anim_name in player.get_animation_list():
				var animation: Animation = player.get_animation(anim_name)
				print("CLIP ", clip_path, " name=", anim_name, " tracks=", animation.get_track_count(), " length=", animation.length)
				for i in range(mini(3, animation.get_track_count())):
					print("TRACK ", animation.track_get_path(i), " type=", animation.track_get_type(i))
		clip_scene.free()
	mannequin.free()
	if missing == 0:
		print("KINEMIQ_IMPORT_PROBE: PASS (all 12 clip scenes load; retarget still requires review)")
	else:
		push_error("KINEMIQ_IMPORT_PROBE: FAIL (%d clips unavailable)" % missing)
	quit(missing)

func _load_scene(path: String) -> Node:
	if not ResourceLoader.exists(path):
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return null
	return packed.instantiate()

func _find_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for node in root.find_children("*", "AnimationPlayer", true, false):
		return node as AnimationPlayer
	return null

func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root
	for node in root.find_children("*", "Skeleton3D", true, false):
		return node as Skeleton3D
	return null
