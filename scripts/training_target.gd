extends CharacterBody3D
## Reusable combatant with pursuit, telegraphed attacks, committed lunges and hit reactions.

signal boss_phase_changed(phase: int, previous_phase: int)
signal boss_defeated

const GRAVITY := 24.0
const MOVE_SPEED := 4.4
const MOVE_ACCELERATION := 18.0
const STOP_DISTANCE := 2.15
const ATTACK_DISTANCE := 3.45
const ATTACK_WINDUP := 0.62
const ATTACK_COOLDOWN := 1.9
const ATTACK_DAMAGE := 12.0
const LUNGE_SPEED := 7.2
const LUNGE_DURATION := 0.18
const AIR_CHASE_SPEED := 5.2
const AIR_VERTICAL_ACCELERATION := 12.0
const AIR_ATTACK_DISTANCE := 3.8
const VFXPoolScript = preload("res://scripts/vfx_pool.gd")

var archetype := "standard"
var health := 100.0
var max_health := 100.0
var attack_damage := ATTACK_DAMAGE
var move_speed := MOVE_SPEED
var attack_windup := ATTACK_WINDUP
var attack_cooldown_duration := ATTACK_COOLDOWN
var is_aerial := false
var visual_scale := 1.0
var _configured := false
var attack_cooldown := 1.2
var telegraph_timer := 0.0
var stagger_timer := 0.0
var lunge_timer := 0.0
var target_material: StandardMaterial3D
var target_mesh: MeshInstance3D
var defeated_removes_target := false
var _hero: CharacterBody3D
var _combat_capture_readability_timer := 0.0
var _combat_capture_readability_reported := false
var _attack_direction := Vector3.ZERO
var _hit_reaction_timer := 0.0
var _hit_reaction_strength := 0.0
var _hit_reaction_roll := 0.0
var _base_mesh_scale := Vector3.ONE
var _base_mesh_rotation := Vector3.ZERO
var _base_color := Color(0.78, 0.18, 0.12)
var telegraph_ring: MeshInstance3D
var boss_telegraph_outer: MeshInstance3D
var boss_telegraph_outer_material: StandardMaterial3D
var telegraph_ring_material: StandardMaterial3D
var boss_phase := 0
var boss_attack_radius := 5.2
var boss_lunge_speed := LUNGE_SPEED
var boss_lunge_duration := LUNGE_DURATION
var boss_health_bar: Node3D
var boss_health_fill: MeshInstance3D
var boss_health_label: Label3D
var boss_damage_level := 0
var boss_damage_crack_overlays: Array[MeshInstance3D] = []
var enemy_tier := "low"
var super_armor := false
var unblockable_attack := false
var telegraph_color := Color(0.96, 0.96, 0.88)
var _vfx_pool: Node

func configure_archetype(kind: String) -> void:
	var normalized_kind := kind
	match kind:
		"fodder":
			normalized_kind = "striker"
		"elite":
			normalized_kind = "bruiser"
		"viltrumite":
			normalized_kind = "aerial"
	archetype = normalized_kind
	match normalized_kind:
		"striker":
			max_health = 75.0
			attack_damage = 8.0
			move_speed = 6.6
			attack_windup = 0.38
			attack_cooldown_duration = 1.25
			visual_scale = 0.88
			_base_color = Color(0.94, 0.52, 0.12)
		"bruiser":
			max_health = 180.0
			attack_damage = 22.0
			move_speed = 2.8
			attack_windup = 0.92
			attack_cooldown_duration = 2.5
			visual_scale = 1.28
			_base_color = Color(0.52, 0.16, 0.20)
		"aerial":
			max_health = 95.0
			attack_damage = 13.0
			move_speed = 4.8
			attack_windup = 0.56
			attack_cooldown_duration = 1.75
			visual_scale = 0.96
			is_aerial = true
			_base_color = Color(0.18, 0.48, 0.82)
		"boss":
			max_health = 360.0
			attack_damage = 30.0
			move_speed = 3.25
			attack_windup = 1.1
			attack_cooldown_duration = 2.8
			visual_scale = 1.65
			_base_color = Color(0.36, 0.12, 0.52)
		_:
			archetype = "standard"
	health = max_health
	_configured = true
	enemy_tier = VFXPoolScript.tier_for_archetype(archetype)
	var tier_profile: Dictionary = VFXPoolScript.get_enemy_tier_profile(enemy_tier)
	super_armor = bool(tier_profile.get("super_armor", false))
	unblockable_attack = bool(tier_profile.get("unblockable", false))
	var tier_color: Variant = tier_profile.get("telegraph_color", Color.WHITE)
	if tier_color is Color:
		telegraph_color = tier_color
	if target_mesh != null:
		_apply_archetype_visuals()

func _apply_archetype_visuals() -> void:
	target_mesh.scale = Vector3.ONE * visual_scale
	target_material.albedo_color = _base_color
	if archetype == "aerial":
		target_mesh.position.y = 1.1
	else:
		target_mesh.position.y = 0.9
	if archetype == "boss":
		target_mesh.mesh = SphereMesh.new()
		var sphere := target_mesh.mesh as SphereMesh
		sphere.radius = 0.7
		sphere.height = 1.4
		_build_boss_humanoid_silhouette()

func _build_boss_humanoid_silhouette() -> void:
	# Original armoured body silhouette; the sphere remains the damage core for existing crack overlays.
	var head := SphereMesh.new()
	head.radius = 0.34
	head.height = 0.68
	_add_boss_visual_piece("BossHead", head, Vector3(0.0, 0.98, 0.0))
	var armour_material := StandardMaterial3D.new()
	armour_material.albedo_color = Color(0.055, 0.085, 0.15)
	armour_material.metallic = 0.76
	armour_material.roughness = 0.31
	var chest := BoxMesh.new()
	chest.size = Vector3(0.88, 1.02, 0.26)
	_add_boss_visual_piece("BossChestArmour", chest, Vector3(0.0, 0.12, -0.49), Vector3.ZERO, armour_material)

	# Tuned: high-contrast face and chest landmarks keep the original boss readable at mobile view distances.
	var visor_material := StandardMaterial3D.new()
	visor_material.albedo_color = Color(0.018, 0.045, 0.085)
	visor_material.metallic = 0.78
	visor_material.roughness = 0.24
	visor_material.emission_enabled = true
	visor_material.emission = Color(0.035, 0.52, 0.95)
	visor_material.emission_energy_multiplier = 1.35
	var visor := BoxMesh.new()
	visor.size = Vector3(0.48, 0.16, 0.075)
	_add_boss_visual_piece("BossVisor", visor, Vector3(0.0, 1.02, -0.315), Vector3.ZERO, visor_material)

	var crest := PrismMesh.new()
	crest.size = Vector3(0.22, 0.34, 0.18)
	_add_boss_visual_piece("BossHelmetCrest", crest, Vector3(0.0, 1.38, -0.02), Vector3.ZERO, armour_material)

	var emblem_material := StandardMaterial3D.new()
	emblem_material.albedo_color = Color(0.98, 0.58, 0.16)
	emblem_material.metallic = 0.42
	emblem_material.roughness = 0.3
	emblem_material.emission_enabled = true
	emblem_material.emission = Color(0.7, 0.16, 0.025)
	emblem_material.emission_energy_multiplier = 0.65
	var chest_emblem := BoxMesh.new()
	chest_emblem.size = Vector3(0.28, 0.38, 0.075)
	_add_boss_visual_piece("BossChestEmblem", chest_emblem, Vector3(0.0, 0.18, -0.635), Vector3(0.0, 0.0, 45.0), emblem_material)

	var belt := BoxMesh.new()
	belt.size = Vector3(0.72, 0.18, 0.32)
	_add_boss_visual_piece("BossWaistArmour", belt, Vector3(0.0, -0.50, -0.12), Vector3.ZERO, armour_material)
	var shoulder := SphereMesh.new()
	shoulder.radius = 0.29
	shoulder.height = 0.58
	_add_boss_visual_piece("BossLeftShoulder", shoulder, Vector3(-0.66, 0.38, 0.0), Vector3.ZERO, armour_material)
	_add_boss_visual_piece("BossRightShoulder", shoulder, Vector3(0.66, 0.38, 0.0), Vector3.ZERO, armour_material)
	var arm := CapsuleMesh.new()
	arm.radius = 0.19
	arm.height = 0.96
	_add_boss_visual_piece("BossLeftArm", arm, Vector3(-0.72, -0.20, 0.0), Vector3(0.0, 0.0, -16.0), armour_material)
	_add_boss_visual_piece("BossRightArm", arm, Vector3(0.72, -0.20, 0.0), Vector3(0.0, 0.0, 16.0), armour_material)
	var gauntlet := BoxMesh.new()
	gauntlet.size = Vector3(0.34, 0.46, 0.23)
	_add_boss_visual_piece("BossLeftGauntlet", gauntlet, Vector3(-0.76, -0.40, -0.12), Vector3.ZERO, armour_material)
	_add_boss_visual_piece("BossRightGauntlet", gauntlet, Vector3(0.76, -0.40, -0.12), Vector3.ZERO, armour_material)
	var leg := CapsuleMesh.new()
	leg.radius = 0.22
	leg.height = 1.02
	_add_boss_visual_piece("BossLeftLeg", leg, Vector3(-0.28, -1.03, 0.0), Vector3.ZERO, armour_material)
	_add_boss_visual_piece("BossRightLeg", leg, Vector3(0.28, -1.03, 0.0), Vector3.ZERO, armour_material)
	var greave := BoxMesh.new()
	greave.size = Vector3(0.36, 0.56, 0.25)
	_add_boss_visual_piece("BossLeftGreave", greave, Vector3(-0.28, -1.12, -0.17), Vector3.ZERO, armour_material)
	_add_boss_visual_piece("BossRightGreave", greave, Vector3(0.28, -1.12, -0.17), Vector3.ZERO, armour_material)

func _add_boss_visual_piece(piece_name: String, piece_mesh: Mesh, piece_position: Vector3, piece_rotation: Vector3 = Vector3.ZERO, piece_material: Material = null) -> void:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = piece_mesh
	piece.position = piece_position
	piece.rotation_degrees = piece_rotation
	piece.material_override = piece_material if piece_material != null else target_material
	target_mesh.add_child(piece)


func _ensure_vfx_pool() -> void:
	_vfx_pool = get_tree().get_first_node_in_group("vfx_pool")
	if _vfx_pool != null:
		return
	var scene_root := get_tree().root
	var pending_pool: Variant = null
	if scene_root.has_meta("pending_vfx_pool"):
		pending_pool = scene_root.get_meta("pending_vfx_pool")
	if pending_pool is Node3D and is_instance_valid(pending_pool):
		_vfx_pool = pending_pool
		return
	var pool := VFXPoolScript.new() as Node3D
	pool.name = "VFXPool"
	scene_root.set_meta("pending_vfx_pool", pool)
	scene_root.call_deferred("add_child", pool)
	_vfx_pool = pool

func _create_tier_telegraph() -> void:
	telegraph_ring = MeshInstance3D.new()
	telegraph_ring.name = "EnemyAttackTelegraph"
	var ring := TorusMesh.new()
	var profile: Dictionary = VFXPoolScript.get_enemy_tier_profile(enemy_tier)
	var radius := float(profile.get("telegraph_radius", 1.2))
	ring.inner_radius = maxf(0.25, radius - 0.15)
	ring.outer_radius = radius
	telegraph_ring.mesh = ring
	telegraph_ring.rotation_degrees.x = 90.0
	telegraph_ring.position.y = 0.08
	telegraph_ring.visible = false
	telegraph_ring_material = StandardMaterial3D.new()
	telegraph_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	telegraph_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	telegraph_ring_material.albedo_color = Color(telegraph_color.r, telegraph_color.g, telegraph_color.b, 0.78)
	telegraph_ring_material.emission_enabled = true
	telegraph_ring_material.emission = telegraph_color
	telegraph_ring_material.emission_energy_multiplier = 1.7
	telegraph_ring.material_override = telegraph_ring_material
	add_child(telegraph_ring)

func _ready() -> void:
	_ensure_vfx_pool()
	add_to_group("training_targets")
	target_mesh = MeshInstance3D.new()
	target_mesh.name = "EnemyBody"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.55
	capsule.height = 1.8
	target_mesh.mesh = capsule
	target_material = StandardMaterial3D.new()
	target_material.albedo_color = _base_color
	target_material.roughness = 0.46
	target_material.metallic = 0.12
	target_mesh.material_override = target_material
	target_mesh.position.y = 0.9
	add_child(target_mesh)
	_apply_archetype_visuals()
	if name == "CombatClipTrainingTarget":
		configure_archetype("bruiser")
		# Capture-only scale improves opponent readability without changing collision or hit range.
		target_mesh.position.x = 1.25
		target_mesh.scale *= 1.30
	_base_mesh_scale = target_mesh.scale
	_base_mesh_rotation = target_mesh.rotation
	if archetype != "boss":
		_create_tier_telegraph()
	if archetype == "boss":
		telegraph_ring = MeshInstance3D.new()
		telegraph_ring.name = "BossAttackWarning"
		var ring := TorusMesh.new()
		ring.inner_radius = 4.35
		ring.outer_radius = 4.55
		telegraph_ring.mesh = ring
		telegraph_ring.position.y = 0.08
		telegraph_ring.visible = false
		telegraph_ring_material = StandardMaterial3D.new()
		telegraph_ring_material.albedo_color = Color(1.0, 0.22, 0.06, 0.72)
		telegraph_ring_material.emission = Color(1.0, 0.12, 0.025)
		telegraph_ring_material.emission_energy_multiplier = 1.8
		telegraph_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		telegraph_ring.material_override = telegraph_ring_material
		add_child(telegraph_ring)
		boss_telegraph_outer = MeshInstance3D.new()
		boss_telegraph_outer.name = "BossAttackOuterWarning"
		var outer_ring := TorusMesh.new()
		outer_ring.inner_radius = 6.0
		outer_ring.outer_radius = 6.24
		boss_telegraph_outer.mesh = outer_ring
		boss_telegraph_outer.position.y = 0.10
		boss_telegraph_outer.visible = false
		boss_telegraph_outer_material = StandardMaterial3D.new()
		boss_telegraph_outer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		boss_telegraph_outer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		boss_telegraph_outer_material.albedo_color = Color(1.0, 0.32, 0.06, 0.42)
		boss_telegraph_outer_material.emission_enabled = true
		boss_telegraph_outer_material.emission = Color(1.0, 0.12, 0.025)
		boss_telegraph_outer_material.emission_energy_multiplier = 1.1
		boss_telegraph_outer.material_override = boss_telegraph_outer_material
		add_child(boss_telegraph_outer)
		_create_boss_health_bar()
		_create_boss_damage_visuals()
		_update_boss_phase()
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	add_child(collision)
	_hero = get_tree().get_first_node_in_group("player") as CharacterBody3D

func _create_boss_health_bar() -> void:
	boss_health_bar = Node3D.new()
	boss_health_bar.name = "BossHealthBar"
	boss_health_bar.position = Vector3(0.0, 3.35, 0.0)
	add_child(boss_health_bar)

	var background := MeshInstance3D.new()
	background.name = "HealthBarBackground"
	var background_mesh := BoxMesh.new()
	background_mesh.size = Vector3(2.5, 0.16, 0.08)
	background.mesh = background_mesh
	var background_material := StandardMaterial3D.new()
	background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	background_material.albedo_color = Color(0.035, 0.025, 0.055, 0.96)
	background_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	background.material_override = background_material
	boss_health_bar.add_child(background)

	boss_health_fill = MeshInstance3D.new()
	boss_health_fill.name = "HealthBarFill"
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(2.5, 0.12, 0.09)
	boss_health_fill.mesh = fill_mesh
	boss_health_fill.position = Vector3(0.0, 0.0, -0.055)
	var fill_material := StandardMaterial3D.new()
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.albedo_color = Color(0.75, 0.12, 0.30)
	boss_health_fill.material_override = fill_material
	boss_health_bar.add_child(boss_health_fill)

	boss_health_label = Label3D.new()
	boss_health_label.name = "BossPhaseLabel"
	boss_health_label.position = Vector3(0.0, 0.28, 0.0)
	boss_health_label.font_size = 32
	boss_health_label.pixel_size = 0.006
	boss_health_label.modulate = Color(1.0, 0.82, 0.9)
	boss_health_label.outline_size = 6
	boss_health_bar.add_child(boss_health_label)
	_update_boss_health_bar()

func _create_boss_damage_visuals() -> void:
	if target_mesh == null:
		return
	var phase_two_paths: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-0.42, 0.28), Vector2(-0.28, 0.20), Vector2(-0.22, 0.02), Vector2(-0.08, -0.14)]),
		PackedVector2Array([Vector2(0.40, 0.26), Vector2(0.26, 0.12), Vector2(0.18, -0.08), Vector2(0.02, -0.22)]),
		PackedVector2Array([Vector2(0.02, 0.48), Vector2(-0.04, 0.32), Vector2(-0.16, 0.20)])
	]
	var phase_three_paths: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-0.40, -0.26), Vector2(-0.26, -0.10), Vector2(-0.12, 0.02)]),
		PackedVector2Array([Vector2(0.34, -0.35), Vector2(0.20, -0.22), Vector2(0.12, -0.04)]),
		PackedVector2Array([Vector2(-0.05, -0.48), Vector2(0.02, -0.33), Vector2(0.12, -0.20)])
	]
	var phase_two_overlay := _build_boss_crack_overlay("BossPhaseTwoFractures", phase_two_paths, Color(1.0, 0.58, 0.12))
	var phase_three_overlay := _build_boss_crack_overlay("BossPhaseThreeFractures", phase_three_paths, Color(1.0, 0.16, 0.045))
	boss_damage_crack_overlays.append(phase_two_overlay)
	boss_damage_crack_overlays.append(phase_three_overlay)
	target_mesh.add_child(phase_two_overlay)
	target_mesh.add_child(phase_three_overlay)
	_update_boss_damage_visuals()

func _build_boss_crack_overlay(overlay_name: String, paths: Array[PackedVector2Array], crack_color: Color) -> MeshInstance3D:
	var crack_mesh := ImmediateMesh.new()
	crack_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for path in paths:
		for point_index in range(path.size() - 1):
			crack_mesh.surface_add_vertex(_boss_crack_vertex(path[point_index]))
			crack_mesh.surface_add_vertex(_boss_crack_vertex(path[point_index + 1]))
	crack_mesh.surface_end()
	var overlay := MeshInstance3D.new()
	overlay.name = overlay_name
	overlay.mesh = crack_mesh
	var crack_material := StandardMaterial3D.new()
	crack_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crack_material.albedo_color = crack_color
	crack_material.emission_enabled = true
	crack_material.emission = crack_color
	crack_material.emission_energy_multiplier = 1.6
	overlay.material_override = crack_material
	overlay.visible = false
	return overlay

func _boss_crack_vertex(point: Vector2) -> Vector3:
	var shell_depth := sqrt(maxf(0.49 - point.length_squared(), 0.0))
	return Vector3(point.x, point.y, -shell_depth - 0.012)

func _update_boss_damage_visuals() -> void:
	for overlay_index in range(boss_damage_crack_overlays.size()):
		var overlay := boss_damage_crack_overlays[overlay_index]
		if is_instance_valid(overlay):
			overlay.visible = boss_damage_level > overlay_index

func _update_boss_phase() -> void:
	if archetype != "boss" or max_health <= 0.0:
		return
	var health_ratio := health / max_health
	var next_phase := 3 if health_ratio <= 0.30 else (2 if health_ratio <= 0.65 else 1)
	if next_phase == boss_phase:
		return
	var previous_phase := boss_phase
	boss_phase = next_phase
	match boss_phase:
		1:
			boss_attack_radius = 5.2
			boss_lunge_speed = LUNGE_SPEED
			boss_lunge_duration = LUNGE_DURATION
			attack_damage = 30.0
			move_speed = 3.25
			attack_windup = 1.1
			attack_cooldown_duration = 2.8
			_base_color = Color(0.36, 0.12, 0.52)
		2:
			boss_attack_radius = 6.4
			boss_lunge_speed = 8.8
			boss_lunge_duration = 0.21
			attack_damage = 26.0
			move_speed = 4.0
			attack_windup = 0.95
			attack_cooldown_duration = 2.3
			_base_color = Color(0.68, 0.16, 0.20)
		3:
			boss_attack_radius = 7.4
			boss_lunge_speed = 10.4
			boss_lunge_duration = 0.24
			attack_damage = 38.0
			move_speed = 4.8
			attack_windup = 0.72
			attack_cooldown_duration = 1.75
			_base_color = Color(0.92, 0.20, 0.055)
	if telegraph_ring != null and telegraph_ring.mesh is TorusMesh:
		var ring := telegraph_ring.mesh as TorusMesh
		ring.inner_radius = boss_attack_radius - 0.85
		ring.outer_radius = boss_attack_radius - 0.62
		telegraph_ring_material.albedo_color = _base_color
		telegraph_ring_material.emission = _base_color
	if boss_telegraph_outer != null and boss_telegraph_outer.mesh is TorusMesh:
		var outer := boss_telegraph_outer.mesh as TorusMesh
		outer.inner_radius = boss_attack_radius + 0.45
		outer.outer_radius = boss_attack_radius + 0.72
		boss_telegraph_outer_material.emission = _base_color.lightened(0.20)
	if target_material != null:
		target_material.albedo_color = _base_color
	boss_damage_level = clampi(boss_phase - 1, 0, 2)
	_update_boss_damage_visuals()
	if previous_phase > 0:
		telegraph_timer = 0.0
		if telegraph_ring != null:
			telegraph_ring.visible = false
		attack_cooldown = minf(attack_cooldown, 0.8)
	_update_boss_health_bar()
	if previous_phase > 0:
		boss_phase_changed.emit(boss_phase, previous_phase)
		if _vfx_pool != null and is_instance_valid(_vfx_pool) and _vfx_pool.has_method("spawn_arena_transition"):
			_vfx_pool.call("spawn_arena_transition", boss_phase, global_position)

func _update_boss_health_bar() -> void:
	if boss_health_fill == null or boss_health_label == null:
		return
	var ratio := clampf(health / max_health, 0.0, 1.0) if max_health > 0.0 else 0.0
	boss_health_fill.scale.x = maxf(ratio, 0.001)
	boss_health_fill.position.x = -1.25 * (1.0 - ratio)
	boss_health_label.text = "BOSS // PHASE %d // %d%%" % [maxi(boss_phase, 1), roundi(ratio * 100.0)]

func _process(delta: float) -> void:
	if name == "CombatClipTrainingTarget" and not _combat_capture_readability_reported:
		_combat_capture_readability_timer += delta
		if _combat_capture_readability_timer >= 0.12:
			var capture_camera := get_viewport().get_camera_3d()
			if capture_camera != null and target_mesh != null and is_instance_valid(target_mesh):
				# Project all eight transformed AABB corners so yaw, pitch and lateral extent cannot evade the framing gate.
				var mesh_bounds := target_mesh.get_aabb()
				var mesh_transform := target_mesh.global_transform
				var safe_rect := get_viewport().get_visible_rect().grow(-get_viewport().get_visible_rect().size.x * 0.04)
				var screen_min := Vector2(INF, INF)
				var screen_max := Vector2(-INF, -INF)
				var all_corners_in_front := true
				for corner_index in range(8):
					var corner := mesh_bounds.position
					if corner_index & 1:
						corner.x += mesh_bounds.size.x
					if corner_index & 2:
						corner.y += mesh_bounds.size.y
					if corner_index & 4:
						corner.z += mesh_bounds.size.z
					var world_corner := mesh_transform * corner
					if capture_camera.is_position_behind(world_corner):
						all_corners_in_front = false
					var screen_corner := capture_camera.unproject_position(world_corner)
					screen_min.x = minf(screen_min.x, screen_corner.x)
					screen_min.y = minf(screen_min.y, screen_corner.y)
					screen_max.x = maxf(screen_max.x, screen_corner.x)
					screen_max.y = maxf(screen_max.y, screen_corner.y)
				var screen_bounds := Rect2(screen_min, screen_max - screen_min)
				var projected_height := screen_bounds.size.y
				var readable := all_corners_in_front and safe_rect.encloses(screen_bounds) and projected_height >= 60.0
				print("COMBAT_CLIP_TARGET_READABILITY=%s|PROJECTED_HEIGHT_PX=%.1f|BOUNDS_WIDTH_PX=%.1f|LATERAL_OFFSET=%.2f|ARCHETYPE=%s" % ["PASS" if readable else "FAIL", projected_height, screen_bounds.size.x, target_mesh.position.x, archetype])
				_combat_capture_readability_reported = true
	if archetype == "boss":
		_update_boss_phase()
		_update_boss_health_bar()
		if boss_health_bar != null:
			var camera := get_viewport().get_camera_3d()
			if camera != null:
				boss_health_bar.look_at(camera.global_position, Vector3.UP)
	_hit_reaction_timer = maxf(0.0, _hit_reaction_timer - delta)
	if target_mesh == null or not is_instance_valid(target_mesh):
		return
	var reaction := clampf(_hit_reaction_timer / 0.24, 0.0, 1.0)
	var pulse := sin(reaction * PI) * _hit_reaction_strength
	target_mesh.scale = _base_mesh_scale * Vector3(1.0 + pulse * 0.12, 1.0 - pulse * 0.08, 1.0 + pulse * 0.12)
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var recoil_tilt := clampf(horizontal_speed * 0.025, 0.0, 0.22) * reaction
	target_mesh.rotation.x = _base_mesh_rotation.x - recoil_tilt
	target_mesh.rotation.z = _base_mesh_rotation.z + _hit_reaction_roll * reaction
	var flash := clampf(reaction * _hit_reaction_strength, 0.0, 1.0)
	target_material.albedo_color = _base_color.lerp(Color(0.35, 0.88, 1.0), flash)

func _profile_warning_color(urgency: float) -> Color:
	var profile: Dictionary = VFXPoolScript.get_enemy_tier_profile(enemy_tier)
	var base_warning: Color = profile.get("telegraph_color", telegraph_color)
	var urgent_warning: Color = profile.get("urgent_color", Color(1.0, 0.12, 0.025))
	return base_warning.lerp(urgent_warning, clampf(urgency, 0.0, 1.0))

func _physics_process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	stagger_timer = maxf(0.0, stagger_timer - delta)
	lunge_timer = maxf(0.0, lunge_timer - delta)
	if _hero == null or not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _hero == null:
		_brake_horizontal(delta)
		_apply_gravity_and_move(delta)
		return

	var offset := _hero.global_position - global_position
	var flat_offset := Vector3(offset.x, 0.0, offset.z)
	var distance := flat_offset.length()
	var three_d_distance := offset.length()
	var hero_airborne: bool = bool(_hero.get("flying")) or is_aerial
	var direction := flat_offset / distance if distance > 0.001 else Vector3.ZERO
	if direction.length_squared() > 0.001:
		_face_direction(direction, delta)

	if hero_airborne:
		velocity.y = move_toward(velocity.y, clampf(offset.y * 1.35, -AIR_CHASE_SPEED, AIR_CHASE_SPEED), AIR_VERTICAL_ACCELERATION * delta)

	if stagger_timer > 0.0:
		telegraph_timer = 0.0
		lunge_timer = 0.0
		_brake_horizontal(delta, 0.7)
		_apply_gravity_and_move(delta, hero_airborne)
		return

	if telegraph_ring != null:
		telegraph_ring.visible = telegraph_timer > 0.0 and stagger_timer <= 0.0
	if boss_telegraph_outer != null:
		boss_telegraph_outer.visible = archetype == "boss" and telegraph_timer > 0.0 and stagger_timer <= 0.0
		if boss_telegraph_outer.visible:
			boss_telegraph_outer.rotation.y += delta * (1.2 + float(boss_phase) * 0.55)
			var outer_tint := boss_telegraph_outer_material.albedo_color
			outer_tint.a = 0.34 + sin(Time.get_ticks_msec() * 0.009) * 0.10
			boss_telegraph_outer_material.albedo_color = outer_tint
		if telegraph_ring.visible:
			var countdown := clampf(telegraph_timer / maxf(attack_windup, 0.001), 0.0, 1.0)
			var pulse := 1.0 + countdown * 0.18 + sin(Time.get_ticks_msec() * 0.012) * 0.035
			telegraph_ring.scale = Vector3.ONE * pulse
			var urgency := 1.0 - countdown
			if telegraph_timer <= 0.32:
				urgency = maxf(urgency, 0.78)
			var warning_color := _profile_warning_color(urgency)
			telegraph_ring_material.albedo_color = warning_color
			telegraph_ring_material.emission = warning_color
	if telegraph_timer > 0.0:
		telegraph_timer = maxf(0.0, telegraph_timer - delta)
		_brake_horizontal(delta, 1.4)
		target_material.albedo_color = telegraph_color
		if telegraph_timer <= 0.0:
			_resolve_attack(_hero)
		_apply_gravity_and_move(delta, hero_airborne)
		return

	if lunge_timer > 0.0:
		var active_lunge_speed := boss_lunge_speed if archetype == "boss" else LUNGE_SPEED
		velocity.x = _attack_direction.x * active_lunge_speed
		velocity.z = _attack_direction.z * active_lunge_speed
		target_material.albedo_color = Color(0.96, 0.30, 0.12)
		_apply_gravity_and_move(delta, hero_airborne)
		return

	target_material.albedo_color = _base_color
	var attack_distance := boss_attack_radius if archetype == "boss" else (AIR_ATTACK_DISTANCE if hero_airborne else ATTACK_DISTANCE)
	if three_d_distance <= attack_distance and attack_cooldown <= 0.0:
		_attack_direction = direction
		telegraph_timer = attack_windup
		_brake_horizontal(delta, 1.4)
	elif hero_airborne or distance > STOP_DISTANCE:
		var desired := direction * (AIR_CHASE_SPEED if hero_airborne else move_speed)
		velocity.x = move_toward(velocity.x, desired.x, MOVE_ACCELERATION * delta)
		velocity.z = move_toward(velocity.z, desired.z, MOVE_ACCELERATION * delta)
	else:
		_brake_horizontal(delta)
	_apply_gravity_and_move(delta, hero_airborne)

func _face_direction(direction: Vector3, delta: float) -> void:
	var desired_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * 9.0, 0.0, 1.0))

func _brake_horizontal(delta: float, strength: float = 1.0) -> void:
	var brake := MOVE_ACCELERATION * strength * delta
	velocity.x = move_toward(velocity.x, 0.0, brake)
	velocity.z = move_toward(velocity.z, 0.0, brake)

func _apply_gravity_and_move(delta: float, hero_airborne: bool = false) -> void:
	if not hero_airborne:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if not hero_airborne and is_on_floor() and velocity.y < 0.0:
		velocity.y = 0.0

func _resolve_attack(hero: CharacterBody3D) -> void:
	attack_cooldown = attack_cooldown_duration
	_attack_direction = hero.global_position - global_position
	_attack_direction.y = 0.0
	if _attack_direction.length_squared() > 0.001:
		_attack_direction = _attack_direction.normalized()
	var combat := hero.get_node_or_null("CombatSystem")
	if combat != null and combat.call("is_invulnerable"):
		if combat.parry_timer > 0.0:
			combat.call("on_parry_success", self)
			return
		return
	var attack_range := AIR_ATTACK_DISTANCE if hero.flying else ATTACK_DISTANCE
	var distance_to_hero := global_position.distance_to(hero.global_position)
	var boss_area_attack := archetype == "boss" and distance_to_hero <= boss_attack_radius
	if distance_to_hero <= attack_range + 0.35 or boss_area_attack:
		hero.call("take_damage", attack_damage)
		if archetype == "boss":
			# Tuned: phase two sweeps the player off the marked ring; phase three adds a stronger launch to punish staying inside the warning radius.
			var phase_knockback := 2.8 if boss_phase == 2 else (6.2 if boss_phase >= 3 else 0.0)
			var phase_lift := 1.4 if boss_phase == 2 else (3.4 if boss_phase >= 3 else 0.0)
			if phase_knockback > 0.0:
				hero.velocity += _attack_direction * phase_knockback + Vector3.UP * phase_lift
		lunge_timer = boss_lunge_duration if archetype == "boss" else LUNGE_DURATION

func receive_parry_stagger() -> void:
	if super_armor:
		return
	stagger_timer = 1.25
	if telegraph_ring != null:
		telegraph_ring.visible = false
	telegraph_timer = 0.0
	lunge_timer = 0.0
	_hit_reaction_timer = 0.24
	_hit_reaction_strength = 1.0
	target_material.albedo_color = Color(0.20, 0.68, 0.96)

func take_damage(amount: float, impulse: Vector3) -> void:
	var applied_damage := amount * (0.72 if super_armor and archetype != "boss" else 1.0)
	health = maxf(0.0, health - applied_damage)
	velocity += impulse
	# Tuned: visible recoil rolls away from the side of the incoming hit, not only along the forward axis.
	_hit_reaction_roll = clampf(global_basis.x.dot(impulse) * 0.012, -0.18, 0.18)
	if _vfx_pool != null and is_instance_valid(_vfx_pool) and _vfx_pool.has_method("spawn_combat_impact"):
		_vfx_pool.call("spawn_combat_impact", global_position + Vector3.UP * 0.85, clampf(applied_damage / 35.0, 0.5, 2.0), enemy_tier)
	_hit_reaction_timer = 0.24
	_hit_reaction_strength = clampf(amount / 45.0, 0.35, 1.0)
	telegraph_timer = 0.0
	lunge_timer = 0.0
	if health <= 0.0:
		if defeated_removes_target:
			if archetype == "boss":
				boss_defeated.emit()
			queue_free()
			return
		health = max_health
		global_position = Vector3(0, 1, -8)
		velocity = Vector3.ZERO
		stagger_timer = 0.0
		_hit_reaction_timer = 0.0
		_hit_reaction_roll = 0.0
	else:
		if not super_armor:
			stagger_timer = maxf(stagger_timer, 0.32)
	if telegraph_ring != null:
		telegraph_ring.visible = false
	_update_boss_phase()
	_update_boss_health_bar()
	if target_material != null:
		target_material.albedo_color = Color(0.20, 0.68, 0.96)
