extends SceneTree

const CANDIDATE_PATH := "res://assets/characters/qa_candidate/Invincible_Hero.glb"
const CAPTURE_DIRECTORY := "res://build"
const TARGET_CLIPS := ["Walk", "Punch combo", "Jump"]

func _initialize() -> void:
	call_deferred("_render_previews")

func _render_previews() -> void:
	var packed := load(CANDIDATE_PATH) as PackedScene
	if packed == null:
		push_error("HERO_CANDIDATE_PREVIEW=FAIL|PACKED_SCENE_MISSING")
		quit(1)
		return
	var world := Node3D.new()
	root.add_child(world)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.055, 0.075, 0.11)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.78, 0.9)
	environment.ambient_light_energy = 0.8
	environment_node.environment = environment
	world.add_child(environment_node)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32.0, -28.0, 0.0)
	key.light_energy = 2.0
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12.0, 145.0, 0.0)
	fill.light_energy = 0.7
	world.add_child(fill)
	var actor := packed.instantiate() as Node3D
	if actor == null:
		push_error("HERO_CANDIDATE_PREVIEW=FAIL|INSTANCE_FAILED")
		quit(1)
		return
	world.add_child(actor)
	await process_frame
	var bounds_state := {"has_bounds": false, "bounds": AABB()}
	_accumulate_bounds(actor, bounds_state)
	if not bool(bounds_state["has_bounds"]):
		push_error("HERO_CANDIDATE_PREVIEW=FAIL|NO_RENDERABLE_BOUNDS")
		quit(1)
		return
	var bounds: AABB = bounds_state["bounds"]
	var center := bounds.get_center()
	var camera := Camera3D.new()
	camera.current = true
	camera.fov = 34.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	world.add_child(camera)
	var viewport_size := Vector2(900.0, 900.0)
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var half_fov_tangent := tan(deg_to_rad(camera.fov * 0.5))
	var vertical_distance := bounds.size.y * 0.5 / maxf(half_fov_tangent, 0.001)
	var horizontal_distance := bounds.size.x * 0.5 / maxf(half_fov_tangent * aspect, 0.001)
	var camera_distance := maxf(vertical_distance, horizontal_distance) * 1.28 + bounds.size.z * 0.5
	camera.position = center + Vector3(0.0, 0.0, camera_distance)
	camera.look_at(center, Vector3.UP)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIRECTORY))
	var neutral_saved: bool = await _capture("neutral")
	if not neutral_saved:
		quit(1)
		return
	var players := actor.find_children("*", "AnimationPlayer", true, false)
	var available_clips: Array[String] = []
	for player_value in players:
		var listed_player := player_value as AnimationPlayer
		if listed_player == null:
			continue
		for clip_name in listed_player.get_animation_list():
			available_clips.append(str(clip_name))
	print("HERO_CANDIDATE_AVAILABLE_CLIPS=%s" % JSON.stringify(available_clips))
	var combo_aliases: Array[String] = _clip_aliases("Punch combo")
	var combo_clip_score := _clip_match_score("Punch combo (jab_ cross_ hook)", "Punch combo", combo_aliases)
	var short_punch_score := _clip_match_score("Punch", "Punch combo", combo_aliases)
	if combo_clip_score <= short_punch_score:
		push_error("HERO_CANDIDATE_CLIP_MATCHER_TEST=FAIL|COMBO=%d|PUNCH=%d" % [combo_clip_score, short_punch_score])
		quit(1)
		return
	print("HERO_CANDIDATE_CLIP_MATCHER_TEST=PASS|COMBO=%d|PUNCH=%d" % [combo_clip_score, short_punch_score])
	var captured_clips: Array[String] = []
	var animation_sample_count := 0
	for target_clip in TARGET_CLIPS:
		var clip_player: AnimationPlayer
		var actual_clip := ""
		var best_score := 0
		var aliases: Array[String] = _clip_aliases(str(target_clip))
		for player_value in players:
			var player := player_value as AnimationPlayer
			if player == null:
				continue
			for clip_name in player.get_animation_list():
				var score := _clip_match_score(str(clip_name), str(target_clip), aliases)
				if score > best_score:
					best_score = score
					clip_player = player
					actual_clip = str(clip_name)
		if clip_player == null:
			push_error("HERO_CANDIDATE_PREVIEW=FAIL|MISSING_CLIP=%s|AVAILABLE=%s" % [target_clip, JSON.stringify(available_clips)])
			quit(1)
			return
		if target_clip == "Punch combo" and not _normalize_clip_name(actual_clip).begins_with("punch combo"):
			push_error("HERO_CANDIDATE_PREVIEW=FAIL|SEMANTIC_CLIP_MISMATCH=%s|EXPECTED=Punch combo" % actual_clip)
			quit(1)
			return
		print("HERO_CANDIDATE_CLIP_MATCH=%s|ACTUAL=%s|SCORE=%d" % [target_clip, actual_clip, best_score])
		var animation := clip_player.get_animation(actual_clip)
		var safe_name: String = str(target_clip).to_lower().replace(" ", "-")
		var sample_fractions: Array[float] = [0.35]
		if target_clip == "Punch combo":
			sample_fractions = [0.15, 0.35, 0.55, 0.75, 0.90]
		elif target_clip == "Jump":
			sample_fractions = [0.20, 0.40, 0.60, 0.80]
		for sample_index in range(sample_fractions.size()):
			var sample_fraction := sample_fractions[sample_index]
			clip_player.stop()
			clip_player.play(actual_clip)
			clip_player.seek(animation.length * sample_fraction, true)
			clip_player.pause()
			await process_frame
			if not _reframe_camera(actor, camera, viewport_size):
				push_error("HERO_CANDIDATE_PREVIEW=FAIL|POSE_BOUNDS_MISSING|CLIP=%s|SAMPLE=%d" % [target_clip, sample_index])
				quit(1)
				return
			var capture_label := safe_name if sample_index == 0 else "%s-phase-%02d" % [safe_name, sample_index + 1]
			if not await _capture(capture_label):
				quit(1)
				return
			animation_sample_count += 1
			print("HERO_CANDIDATE_ANIMATION_SAMPLE=PASS|CLIP=%s|FRACTION=%.2f|CAPTURE=%s" % [target_clip, sample_fraction, capture_label])
		captured_clips.append(target_clip)
	print("HERO_CANDIDATE_PREVIEW=PASS|BOUNDS_DERIVED=YES|CAPTURE=neutral")
	print("HERO_CANDIDATE_ANIMATION_PREVIEW=PASS|CLIPS=%s|SAMPLES=%d" % [str(captured_clips), animation_sample_count])
	quit(0)

func _accumulate_bounds(node: Node, state: Dictionary) -> void:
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
				var point := mesh_instance.global_transform * corner
				if not bool(state["has_bounds"]):
					state["bounds"] = AABB(point, Vector3.ZERO)
					state["has_bounds"] = true
				else:
					var current: AABB = state["bounds"]
					state["bounds"] = current.expand(point)
	if node is Skeleton3D:
		var skeleton := node as Skeleton3D
		skeleton.force_update_all_bone_transforms()
		var joint_margin := Vector3.ONE * 0.14
		for bone_index in range(skeleton.get_bone_count()):
			var joint_position := skeleton.global_transform * skeleton.get_bone_global_pose(bone_index).origin
			if not bool(state["has_bounds"]):
				state["bounds"] = AABB(joint_position - joint_margin, joint_margin * 2.0)
				state["has_bounds"] = true
			else:
				var current_bounds: AABB = state["bounds"]
				state["bounds"] = current_bounds.expand(joint_position + joint_margin).expand(joint_position - joint_margin)
	for child in node.get_children():
		_accumulate_bounds(child, state)

func _reframe_camera(actor: Node3D, camera: Camera3D, viewport_size: Vector2) -> bool:
	var bounds_state := {"has_bounds": false, "bounds": AABB()}
	_accumulate_bounds(actor, bounds_state)
	if not bool(bounds_state["has_bounds"]):
		return false
	var bounds: AABB = bounds_state["bounds"]
	var center := bounds.get_center()
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var half_fov_tangent := tan(deg_to_rad(camera.fov * 0.5))
	var vertical_distance := bounds.size.y * 0.5 / maxf(half_fov_tangent, 0.001)
	var horizontal_distance := bounds.size.x * 0.5 / maxf(half_fov_tangent * aspect, 0.001)
	var camera_distance := maxf(vertical_distance, horizontal_distance) * 1.42 + bounds.size.z * 0.5
	camera.position = center + Vector3(0.0, 0.0, camera_distance)
	camera.look_at(center, Vector3.UP)
	return true

func _capture(label: String) -> bool:
	for frame in range(4):
		await process_frame
	var image := root.get_viewport().get_texture().get_image()
	var output_path := ProjectSettings.globalize_path("%s/hero-candidate-preview-%s.png" % [CAPTURE_DIRECTORY, label])
	var error := image.save_png(output_path)
	if error != OK:
		push_error("HERO_CANDIDATE_PREVIEW=FAIL|PNG_WRITE_ERROR=%d|CAPTURE=%s" % [error, label])
		return false
	print("HERO_CANDIDATE_PREVIEW_CAPTURE=PASS|LABEL=%s|PATH=%s" % [label, output_path])
	return true

func _normalize_clip_name(value: String) -> String:
	var normalized := value.to_lower().replace("_", " ").replace("-", " ").strip_edges()
	while normalized.contains("  "):
		normalized = normalized.replace("  ", " ")
	return normalized

func _clip_match_score(clip_name: String, target_clip: String, aliases: Array[String]) -> int:
	var normalized := _normalize_clip_name(clip_name)
	var target := _normalize_clip_name(target_clip)
	if normalized == target:
		return 1000
	if normalized.begins_with(target):
		return 900
	if normalized.contains(target):
		return 800
	var best_score := 0
	for alias_value in aliases:
		var alias := _normalize_clip_name(alias_value)
		if normalized == alias:
			best_score = maxi(best_score, 300)
		elif normalized.begins_with(alias):
			best_score = maxi(best_score, 200)
		elif normalized.contains(alias):
			best_score = maxi(best_score, 100)
	return best_score

func _clip_aliases(target_clip: String) -> Array[String]:
	match target_clip.to_lower():
		"walk":
			return ["walk", "locomotion"]
		"punch combo":
			return ["punch combo", "combo", "punch", "combat", "attack", "strike"]
		"jump":
			return ["jump", "leap"]
	return [target_clip.to_lower()]
