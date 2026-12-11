extends Node3D
## Fixed-capacity mobile VFX pool and shared modular environment/rig helpers.

const EFFECT_CAPACITY := 20
const DECAL_CAPACITY := 4
const DEBRIS_CAPACITY := 24
const EFFECT_LIFETIME := 0.46
const DECAL_LIFETIME := 1.25
const VisualsClipQA = preload("res://src/qa/visuals_clip_qa.gd")

var _rings: Array[MeshInstance3D] = []
var _ring_materials: Array[StandardMaterial3D] = []
var _ring_timers: Array[float] = []
var _ring_start_scales: Array[float] = []
var _decals: Array[Decal] = []
var _decal_timers: Array[float] = []
var _ring_cursor := 0
var _decal_cursor := 0
var _last_impact_slot := -1
var _last_impact_tier := ""
var _debris_batch: MultiMeshInstance3D
var _debris_timer := 0.0
var _hit_stop_until_msec := 0
var _previous_time_scale := 1.0
var _spawn_count := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("vfx_pool")
	_prewarm()
	if OS.get_cmdline_user_args().has("--capture-visuals-clip"):
		call_deferred("_run_visuals_clip_vfx_checks")

func _prewarm() -> void:
	for index in range(EFFECT_CAPACITY):
		var ring := MeshInstance3D.new()
		ring.name = "PooledImpact_%02d" % index
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.20
		ring_mesh.outer_radius = 0.34
		ring.mesh = ring_mesh
		ring.rotation_degrees.x = 90.0
		ring.visible = false
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(1.0, 0.88, 0.65, 0.0)
		material.emission_enabled = true
		material.emission = Color(1.0, 0.48, 0.12)
		material.emission_energy_multiplier = 1.6
		ring.material_override = material
		add_child(ring)
		_rings.append(ring)
		_ring_materials.append(material)
		_ring_timers.append(0.0)
		_ring_start_scales.append(0.72)

	var crater_image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var radius := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var alpha := 0.78 if radius >= 0.55 and radius <= 0.93 else 0.0
			crater_image.set_pixel(x, y, Color(0.025, 0.018, 0.018, alpha))
	var crater_texture := ImageTexture.create_from_image(crater_image)
	for index in range(DECAL_CAPACITY):
		var decal := Decal.new()
		decal.name = "PooledGroundCrater_%02d" % index
		decal.size = Vector3(2.8, 0.7, 2.8)
		decal.texture_albedo = crater_texture
		decal.visible = false
		add_child(decal)
		_decals.append(decal)
		_decal_timers.append(0.0)

	_debris_batch = MultiMeshInstance3D.new()
	_debris_batch.name = "PooledDebrisBurst"
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = DEBRIS_CAPACITY
	multimesh.visible_instance_count = 0
	_debris_batch.multimesh = multimesh
	var debris_material := StandardMaterial3D.new()
	debris_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	debris_material.albedo_color = Color(0.96, 0.42, 0.12)
	debris_material.emission_enabled = true
	debris_material.emission = Color(0.72, 0.16, 0.035)
	debris_material.emission_energy_multiplier = 0.8
	_debris_batch.material_override = debris_material
	_debris_batch.visible = false
	add_child(_debris_batch)

func _process(delta: float) -> void:
	if _hit_stop_until_msec > 0 and Time.get_ticks_msec() >= _hit_stop_until_msec:
		Engine.time_scale = _previous_time_scale
		_hit_stop_until_msec = 0

	for index in range(_rings.size()):
		if _ring_timers[index] <= 0.0:
			continue
		_ring_timers[index] = maxf(0.0, _ring_timers[index] - delta)
		var progress := 1.0 - _ring_timers[index] / EFFECT_LIFETIME
		_rings[index].scale = Vector3.ONE * lerpf(_ring_start_scales[index], 2.1, progress)
		var tint := _ring_materials[index].albedo_color
		tint.a = 0.88 * (1.0 - progress)
		_ring_materials[index].albedo_color = tint
		if _ring_timers[index] <= 0.0:
			_rings[index].visible = false

	for index in range(_decals.size()):
		if _decal_timers[index] <= 0.0:
			continue
		_decal_timers[index] = maxf(0.0, _decal_timers[index] - delta)
		if _decal_timers[index] <= 0.0:
			_decals[index].visible = false

	if _debris_timer > 0.0:
		_debris_timer = maxf(0.0, _debris_timer - delta)
		if _debris_timer <= 0.0 and _debris_batch != null:
			_debris_batch.visible = false
			if _debris_batch.multimesh != null:
				_debris_batch.multimesh.visible_instance_count = 0

static func tier_for_archetype(kind: String) -> String:
	match kind:
		"striker", "fodder", "standard":
			return "low"
		"bruiser", "elite":
			return "mid"
		"aerial", "viltrumite":
			return "high"
		"boss":
			return "boss"
		_:
			return "low"

static func get_enemy_tier_profile(tier: String) -> Dictionary:
	match tier:
		"low":
			return {
				"telegraph_color": Color(0.96, 0.96, 0.88),
				"urgent_color": Color(1.0, 0.76, 0.08),
				"super_armor": false,
				"unblockable": false,
				"flying": false,
				"parryable": true,
				"telegraph_radius": 1.2
			}
		"mid":
			return {
				"telegraph_color": Color(0.92, 0.12, 0.08),
				"urgent_color": Color(1.0, 0.025, 0.015),
				"super_armor": true,
				"unblockable": true,
				"flying": false,
				"parryable": false,
				"telegraph_radius": 1.65
			}
		"high":
			return {
				"telegraph_color": Color(0.16, 0.58, 0.98),
				"urgent_color": Color(0.94, 0.16, 0.11),
				"super_armor": false,
				"unblockable": true,
				"flying": true,
				"parryable": false,
				"telegraph_radius": 1.45
			}
		"boss":
			return {
				"telegraph_color": Color(0.96, 0.16, 0.055),
				"urgent_color": Color(1.0, 0.025, 0.01),
				"super_armor": true,
				"unblockable": true,
				"flying": true,
				"parryable": false,
				"telegraph_radius": 5.2
			}
		_:
			return get_enemy_tier_profile("low")

func spawn_combat_impact(world_position: Vector3, strength: float = 1.0, tier: String = "low") -> void:
	if _rings.is_empty():
		return
	var slot := _ring_cursor
	_ring_cursor = (_ring_cursor + 1) % _rings.size()
	var color := Color(0.98, 0.95, 0.78)
	match tier:
		"mid":
			color = Color(1.0, 0.16, 0.055)
		"high":
			color = Color(0.20, 0.68, 1.0)
		"boss":
			color = Color(1.0, 0.075, 0.025)
	var ring := _rings[slot]
	ring.global_position = world_position
	_ring_start_scales[slot] = clampf(0.62 + strength * 0.22, 0.72, 1.28)
	ring.scale = Vector3.ONE * _ring_start_scales[slot]
	ring.visible = true
	_ring_timers[slot] = EFFECT_LIFETIME
	_ring_materials[slot].albedo_color = Color(color.r, color.g, color.b, 0.88)
	_ring_materials[slot].emission = color
	_last_impact_slot = slot
	_last_impact_tier = tier
	_spawn_count += 1
	if tier == "boss" or strength >= 1.7:
		trigger_hit_stop(0.045)

func get_last_impact_visual_telemetry() -> Dictionary:
	if _last_impact_slot < 0 or _last_impact_slot >= _rings.size():
		return {}
	var material := _ring_materials[_last_impact_slot]
	return {
		"visible": _rings[_last_impact_slot].visible,
		"tier": _last_impact_tier,
		"start_scale": _ring_start_scales[_last_impact_slot],
		"color": material.albedo_color,
		"emission_energy": material.emission_energy_multiplier
	}

func _run_visuals_clip_vfx_checks() -> Dictionary:
	await get_tree().process_frame
	var result: Dictionary = VisualsClipQA.run(self)
	var passed := bool(result.get("passed", false))
	var checks: Array = result.get("checks", [])
	print("VISUALS_CLIP_RESULT_HANDOFF=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	return result

func spawn_arena_transition(phase: int, world_position: Vector3) -> void:
	if phase < 2 or phase > 3:
		return
	var tier := "mid" if phase == 2 else "boss"
	spawn_combat_impact(world_position, 2.0, tier)
	spawn_ground_crater(world_position)
	_spawn_debris_burst(world_position, 1.0 if phase == 2 else 1.25)

func spawn_ground_crater(world_position: Vector3) -> void:
	if _decals.is_empty():
		return
	var slot := _decal_cursor
	_decal_cursor = (_decal_cursor + 1) % _decals.size()
	var decal := _decals[slot]
	decal.global_position = world_position + Vector3.UP * 0.035
	decal.rotation_degrees.x = -90.0
	decal.visible = true
	_decal_timers[slot] = DECAL_LIFETIME
	_spawn_count += 1

func _spawn_debris_burst(world_position: Vector3, intensity: float) -> void:
	if _debris_batch == null or _debris_batch.multimesh == null:
		return
	var multimesh := _debris_batch.multimesh
	multimesh.visible_instance_count = DEBRIS_CAPACITY
	for index in range(DEBRIS_CAPACITY):
		var angle := float(index) * TAU / float(DEBRIS_CAPACITY)
		var lift := 0.35 + float(index % 5) * 0.17
		var piece_scale := Vector3(0.08, 0.08, 0.08) * intensity * (0.8 + float(index % 3) * 0.22)
		var basis := Basis(Vector3.UP, angle).scaled(piece_scale)
		var origin := world_position + Vector3(cos(angle) * 0.55, lift, sin(angle) * 0.55)
		multimesh.set_instance_transform(index, Transform3D(basis, origin))
	_debris_batch.visible = true
	_debris_timer = 0.58
	_spawn_count += 1

func trigger_hit_stop(duration_seconds: float = 0.04) -> void:
	if _hit_stop_until_msec > Time.get_ticks_msec():
		return
	_previous_time_scale = Engine.time_scale
	Engine.time_scale = 0.08
	_hit_stop_until_msec = Time.get_ticks_msec() + clampi(roundi(duration_seconds * 1000.0), 1, 80)

func get_pre_warmed_instance_count() -> int:
	return _rings.size() + _decals.size() + (DEBRIS_CAPACITY if _debris_batch != null else 0)

func get_active_effect_count() -> int:
	var count := 0
	for ring in _rings:
		if is_instance_valid(ring) and ring.visible:
			count += 1
	for decal in _decals:
		if is_instance_valid(decal) and decal.visible:
			count += 1
	if _debris_batch != null and _debris_batch.visible:
		count += 1
	return count

func get_spawn_count() -> int:
	return _spawn_count

func get_debris_burst_telemetry() -> Dictionary:
	if _debris_batch == null or _debris_batch.multimesh == null:
		return {}
	return {
		"visible": _debris_batch.visible,
		"visible_instances": _debris_batch.multimesh.visible_instance_count,
		"timer": _debris_timer,
		"capacity": DEBRIS_CAPACITY
	}

func create_ribbon_trail(parent: Node3D, tint: Color, particle_count: int = 18) -> GPUParticles3D:
	if parent == null or not is_instance_valid(parent) or not ClassDB.class_exists("RibbonTrailMesh"):
		return null
	var ribbon := ClassDB.instantiate("RibbonTrailMesh") as Mesh
	if ribbon == null:
		return null
	var particles := GPUParticles3D.new()
	particles.name = "PooledStyle_RibbonTrail"
	particles.amount = clampi(particle_count, 4, 32)
	particles.lifetime = 0.34
	particles.draw_pass_1 = ribbon
	particles.draw_passes = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 1.4
	particles.material_override = material
	parent.add_child(particles)
	particles.emitting = true
	return particles

static func snap_module_to_grid(module: Node3D, grid_size: float = 4.0) -> bool:
	if module == null or not is_instance_valid(module):
		return false
	if not is_equal_approx(grid_size, 4.0) and not is_equal_approx(grid_size, 8.0):
		return false
	var snapped := module.position
	snapped.x = roundf(snapped.x / grid_size) * grid_size
	snapped.y = roundf(snapped.y / grid_size) * grid_size
	snapped.z = roundf(snapped.z / grid_size) * grid_size
	module.position = snapped
	return true

static func create_rooftop_breach_slab(parent: Node3D, local_position: Vector3, size: Vector3 = Vector3(4.0, 0.35, 4.0)) -> StaticBody3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var slab := StaticBody3D.new()
	slab.name = "RooftopBreachSlab"
	slab.position = local_position
	slab.set_meta("breach_health", 100.0)
	slab.add_to_group("breakable_rooftop_slabs")
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "SlabMesh"
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.24, 0.27, 0.32)
	material.roughness = 0.92
	mesh_instance.material_override = material
	slab.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	slab.add_child(collision)
	parent.add_child(slab)
	return slab

static func damage_rooftop_breach_slab(slab: StaticBody3D, damage: float) -> bool:
	if slab == null or not is_instance_valid(slab) or damage <= 0.0 or bool(slab.get_meta("breached", false)):
		return false
	var remaining := maxf(0.0, float(slab.get_meta("breach_health", 100.0)) - damage)
	slab.set_meta("breach_health", remaining)
	if remaining > 0.0:
		return false
	slab.set_meta("breached", true)
	var collision := slab.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null:
		collision.disabled = true
	var mesh_instance := slab.get_node_or_null("SlabMesh") as MeshInstance3D
	if mesh_instance != null:
		mesh_instance.visible = false
	return true

static func create_prop_batch(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], material: Material = null) -> MultiMeshInstance3D:
	if parent == null or not is_instance_valid(parent) or mesh == null or transforms.is_empty():
		return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var batch := MultiMeshInstance3D.new()
	batch.name = "BatchedEnvironmentProps"
	batch.multimesh = multimesh
	batch.material_override = material
	parent.add_child(batch)
	return batch

static func configure_humanoid_skin_rig(actor_root: Node3D, skeleton: Skeleton3D, animation_player: AnimationPlayer) -> Dictionary:
	if actor_root == null or skeleton == null or not is_instance_valid(actor_root) or not is_instance_valid(skeleton):
		return {}
	var humanoid_profile := SkeletonProfileHumanoid.new()
	skeleton.set_meta("humanoid_profile", humanoid_profile)
	var sockets: Dictionary = {}
	var socket_specs: Array[Dictionary] = [
		{"name": "Socket_Goggles", "bones": ["Head"]},
		{"name": "Socket_Cape", "bones": ["Chest", "UpperChest", "Spine2"]},
		{"name": "Socket_Gauntlet_R", "bones": ["RightHand"]},
		{"name": "Socket_Gauntlet_L", "bones": ["LeftHand"]}
	]
	for spec in socket_specs:
		var attachment_name: String = spec["name"]
		var existing := skeleton.get_node_or_null(attachment_name)
		if existing != null:
			sockets[attachment_name] = existing
			continue
		for bone_name in spec["bones"]:
			var bone_index := skeleton.find_bone(bone_name)
			if bone_index < 0:
				continue
			var attachment := BoneAttachment3D.new()
			attachment.name = attachment_name
			attachment.bone_name = skeleton.get_bone_name(bone_index)
			skeleton.add_child(attachment)
			sockets[attachment_name] = attachment
			break

	var animation_tree: AnimationTree
	if animation_player != null and is_instance_valid(animation_player):
		var animation_names: PackedStringArray = animation_player.get_animation_list()
		if not animation_names.is_empty():
			var idle_name := StringName(animation_names[0])
			var left_name := _find_animation_name(animation_names, ["flight_bank_left", "fly_bank_left", "bank_left"])
			var right_name := _find_animation_name(animation_names, ["flight_bank_right", "fly_bank_right", "bank_right"])
			var combat_name := _find_animation_name(animation_names, ["combat_punch", "punch", "heavy_attack", "attack"])
			if left_name.is_empty():
				left_name = idle_name
			if right_name.is_empty():
				right_name = idle_name
			if combat_name.is_empty():
				combat_name = idle_name
			var bank_space := AnimationNodeBlendSpace2D.new()
			bank_space.add_blend_point(_make_animation_node(idle_name), Vector2.ZERO, 0)
			bank_space.add_blend_point(_make_animation_node(left_name), Vector2(-1.0, 0.0), 1)
			bank_space.add_blend_point(_make_animation_node(right_name), Vector2(1.0, 0.0), 2)
			var blend_tree := AnimationNodeBlendTree.new()
			blend_tree.add_node("FlightBank", bank_space, Vector2(-180.0, 0.0))
			blend_tree.add_node("CombatClip", _make_animation_node(combat_name), Vector2(0.0, 180.0))
			blend_tree.add_node("CombatOneShot", AnimationNodeOneShot.new(), Vector2(180.0, 0.0))
			blend_tree.connect_node("CombatOneShot", 0, "FlightBank")
			blend_tree.connect_node("CombatOneShot", 1, "CombatClip")
			blend_tree.connect_node("output", 0, "CombatOneShot")
			animation_tree = actor_root.get_node_or_null("RigAnimationTree") as AnimationTree
			if animation_tree == null:
				animation_tree = AnimationTree.new()
				animation_tree.name = "RigAnimationTree"
				actor_root.add_child(animation_tree)
			animation_tree.anim_player = animation_tree.get_path_to(animation_player)
			animation_tree.tree_root = blend_tree
			animation_tree.active = true
	return {
		"configured": true,
		"humanoid_profile": humanoid_profile,
		"sockets": sockets,
		"animation_tree": animation_tree
	}

static func _make_animation_node(animation_name: StringName) -> AnimationNodeAnimation:
	var animation_node := AnimationNodeAnimation.new()
	animation_node.animation = animation_name
	return animation_node

static func _find_animation_name(animation_names: PackedStringArray, candidates: Array[String]) -> StringName:
	for candidate in candidates:
		if animation_names.has(candidate):
			return StringName(candidate)
	return StringName()

static func swap_skin_mesh(target_mesh: MeshInstance3D, source_mesh: MeshInstance3D) -> bool:
	if target_mesh == null or source_mesh == null or not is_instance_valid(target_mesh) or not is_instance_valid(source_mesh):
		return false
	target_mesh.mesh = source_mesh.mesh
	target_mesh.skin = source_mesh.skin
	target_mesh.skeleton = source_mesh.skeleton
	target_mesh.material_override = source_mesh.material_override
	target_mesh.material_overlay = source_mesh.material_overlay
	return target_mesh.mesh != null

static func apply_hp_damage_blend(mesh_instance: MeshInstance3D, health_ratio: float) -> bool:
	if mesh_instance == null or not is_instance_valid(mesh_instance):
		return false
	var shader_material := mesh_instance.material_override as ShaderMaterial
	if shader_material == null:
		return false
	shader_material.set_shader_parameter("damage_blend", 1.0 - clampf(health_ratio, 0.0, 1.0))
	return true
