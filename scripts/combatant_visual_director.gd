extends Node
## Builds readable comic-book humanoid silhouettes for non-boss combatants.
## The enemy CharacterBody3D and its collision/AI remain authoritative.

const ComicToonShader = preload("res://materials/comic_toon.gdshader")
const ComicOutlineShader = preload("res://materials/comic_outline.gdshader")
const TARGET_SCAN_INTERVAL := 0.22
const OUTLINE_SCALE := 1.075

var _elapsed := 0.0
var _scan_remaining := 0.0
var _records: Array[Dictionary] = []
var _built_combatants := 0
var _built_parts := 0
var _built_outlines := 0

static func archetype_accent(archetype: String) -> Color:
	match archetype:
		"striker":
			return Color(1.0, 0.34, 0.10)
		"bruiser":
			return Color(0.88, 0.075, 0.19)
		"aerial":
			return Color(0.05, 0.66, 0.98)
		_:
			return Color(0.14, 0.42, 0.78)

static func calculate_stride(speed: float, phase: float) -> float:
	return sin(phase) * clampf(maxf(speed, 0.0) / 6.0, 0.0, 1.0) * 0.48

static func _resolve_live_node3d(value: Variant) -> Node3D:
	# Check instance lifetime before any type test or cast; defeated targets may already be freed.
	if not is_instance_valid(value):
		return null
	if not value is Node3D:
		return null
	return value as Node3D

func _ready() -> void:
	add_to_group("combatant_visual_director")
	_run_contract_checks()
	_scan_targets()
	set_process(true)

func _process(delta: float) -> void:
	_elapsed += clampf(delta, 0.0, 0.08)
	_scan_remaining -= delta
	if _scan_remaining <= 0.0:
		_scan_remaining = TARGET_SCAN_INTERVAL
		_scan_targets()
	_animate_targets()

func _run_contract_checks() -> void:
	var live_reference_probe := Node3D.new()
	var stale_reference_probe := Node3D.new()
	stale_reference_probe.free()
	var checks := [
		archetype_accent("striker") != archetype_accent("bruiser"),
		archetype_accent("aerial") != archetype_accent("striker"),
		calculate_stride(0.0, 1.2) == 0.0,
		absf(calculate_stride(100.0, PI * 0.5)) <= 0.48,
		absf(calculate_stride(3.0, PI * 0.5)) > 0.1,
		_resolve_live_node3d(live_reference_probe) == live_reference_probe,
		_resolve_live_node3d(stale_reference_probe) == null
	]
	live_reference_probe.free()
	var passed := true
	for check in checks:
		passed = passed and bool(check)
	print("COMBATANT_VISUAL_CONTRACT=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	if not passed:
		push_error("Combatant visual silhouette/lifecycle contract failed.")

func _scan_targets() -> void:
	if not is_inside_tree():
		return
	for enemy_value in get_tree().get_nodes_in_group("training_targets"):
		var enemy_node := _resolve_live_node3d(enemy_value)
		if enemy_node == null or not enemy_node is CharacterBody3D:
			continue
		var enemy := enemy_node as CharacterBody3D
		if enemy.is_queued_for_deletion():
			continue
		var archetype := str(enemy.get("archetype"))
		if archetype == "boss":
			continue
		var target_mesh_node := _resolve_live_node3d(enemy.get("target_mesh"))
		if target_mesh_node == null or not target_mesh_node is MeshInstance3D:
			continue
		var target_mesh := target_mesh_node as MeshInstance3D
		if target_mesh.is_queued_for_deletion():
			continue
		# The humanoid rig is a sibling of the hidden proxy mesh under the enemy body.
		# Check the authoritative parent so scans remain idempotent after the rig was reparented.
		if enemy.get_node_or_null("CombatantHumanoidRig") != null:
			continue
		_build_humanoid_rig(enemy, target_mesh, archetype)
	_prune_records()

func _toon_material(base: Color, rim: Color, metallic: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ComicToonShader
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("rim_color", rim)
	material.set_shader_parameter("rim_strength", 0.30)
	material.set_shader_parameter("comic_dot_strength", 0.075)
	material.set_shader_parameter("comic_hatch_strength", 0.045)
	material.set_shader_parameter("material_roughness", 0.36)
	material.set_shader_parameter("material_metallic", metallic)
	return material

func _outline_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ComicOutlineShader
	material.set_shader_parameter("outline_color", Color(0.004, 0.008, 0.018))
	material.set_shader_parameter("outline_width", 0.022)
	return material

func _add_piece(parent: Node3D, piece_name: String, mesh: Mesh, local_position: Vector3,
		local_rotation: Vector3, local_scale: Vector3, material: Material,
		ink_material: Material, outlined: bool = true) -> MeshInstance3D:
	if outlined:
		var ink := MeshInstance3D.new()
		ink.name = piece_name + "_Ink"
		ink.mesh = mesh
		ink.position = local_position
		ink.rotation = local_rotation
		ink.scale = local_scale * OUTLINE_SCALE
		ink.material_override = ink_material
		parent.add_child(ink)
		_built_outlines += 1

	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.position = local_position
	piece.rotation = local_rotation
	piece.scale = local_scale
	piece.material_override = material
	parent.add_child(piece)
	_built_parts += 1
	return piece

func _build_humanoid_rig(enemy: CharacterBody3D, target_mesh: MeshInstance3D, archetype: String) -> void:
	var rig := Node3D.new()
	rig.name = "CombatantHumanoidRig"
	# Keep the visual rig separate from the proxy mesh so hiding the proxy does not hide its children.
	enemy.add_child(rig)
	rig.transform = target_mesh.transform
	target_mesh.visible = false

	var accent := archetype_accent(archetype)
	var primary := _toon_material(accent.darkened(0.30), accent.lightened(0.22), 0.42)
	var dark := _toon_material(Color(0.018, 0.035, 0.065), accent, 0.72)
	var bright := _toon_material(accent.lightened(0.25), Color(0.62, 0.92, 1.0), 0.28)
	var ink := _outline_material()

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.225
	head_mesh.height = 0.45
	head_mesh.radial_segments = 32
	head_mesh.rings = 20
	_add_piece(rig, "CombatantHead", head_mesh, Vector3(0.0, 0.86, 0.0), Vector3.ZERO,
		Vector3(0.92, 1.0, 0.82), primary, ink)

	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.30, 0.105, 0.065)
	_add_piece(rig, "CombatantVisor", visor_mesh, Vector3(0.0, 0.88, -0.185), Vector3.ZERO,
		Vector3.ONE, bright, ink, false)

	var chest_mesh := SphereMesh.new()
	chest_mesh.radius = 0.36
	chest_mesh.height = 0.62
	chest_mesh.radial_segments = 32
	chest_mesh.rings = 20
	_add_piece(rig, "CombatantChestArmour", chest_mesh, Vector3(0.0, 0.22, -0.035),
		Vector3.ZERO, Vector3.ONE, primary, ink)

	var crest_mesh := PrismMesh.new()
	crest_mesh.size = Vector3(0.20, 0.25, 0.09)
	_add_piece(rig, "CombatantChestCrest", crest_mesh, Vector3(0.0, 0.22, -0.185),
		Vector3.ZERO, Vector3.ONE, bright, ink, false)

	var shoulder_mesh := SphereMesh.new()
	shoulder_mesh.radius = 0.19
	shoulder_mesh.height = 0.34
	shoulder_mesh.radial_segments = 10
	shoulder_mesh.rings = 6
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		_add_piece(rig, "CombatantShoulder_" + suffix, shoulder_mesh,
			Vector3(side * 0.405, 0.43, 0.0), Vector3.ZERO, Vector3(1.0, 0.85, 0.88),
			bright, ink)

	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.115
	arm_mesh.height = 0.58
	arm_mesh.radial_segments = 24
	arm_mesh.rings = 12
	var left_arm := _add_piece(rig, "CombatantArm_L", arm_mesh,
		Vector3(-0.44, 0.02, 0.0), Vector3(0.0, 0.0, deg_to_rad(-12.0)),
		Vector3.ONE, dark, ink)
	var right_arm := _add_piece(rig, "CombatantArm_R", arm_mesh,
		Vector3(0.44, 0.02, 0.0), Vector3(0.0, 0.0, deg_to_rad(12.0)),
		Vector3.ONE, dark, ink)

	var gauntlet_mesh := SphereMesh.new()
	gauntlet_mesh.radius = 0.145
	gauntlet_mesh.height = 0.27
	gauntlet_mesh.radial_segments = 24
	gauntlet_mesh.rings = 16
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		_add_piece(rig, "CombatantGauntlet_" + suffix, gauntlet_mesh,
			Vector3(side * 0.45, -0.29, -0.035), Vector3.ZERO, Vector3.ONE, bright, ink, false)

	var waist_mesh := SphereMesh.new()
	waist_mesh.radius = 0.235
	waist_mesh.height = 0.25
	waist_mesh.radial_segments = 28
	waist_mesh.rings = 18
	_add_piece(rig, "CombatantWaistArmour", waist_mesh, Vector3(0.0, -0.34, 0.0),
		Vector3.ZERO, Vector3.ONE, dark, ink, false)

	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.145
	leg_mesh.height = 0.64
	leg_mesh.radial_segments = 24
	leg_mesh.rings = 12
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		_add_piece(rig, "CombatantLeg_" + suffix, leg_mesh,
			Vector3(side * 0.16, -0.69, 0.0), Vector3(0.0, 0.0, side * deg_to_rad(4.0)),
			Vector3.ONE, primary, ink)

	var boot_mesh := SphereMesh.new()
	boot_mesh.radius = 0.19
	boot_mesh.height = 0.23
	boot_mesh.radial_segments = 24
	boot_mesh.rings = 16
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		_add_piece(rig, "CombatantBoot_" + suffix, boot_mesh,
			Vector3(side * 0.16, -1.04, -0.055), Vector3.ZERO,
			Vector3.ONE, bright, ink, false)

	if archetype == "aerial":
		var fin_mesh := PrismMesh.new()
		fin_mesh.size = Vector3(0.16, 0.46, 0.10)
		for side in [-1.0, 1.0]:
			_add_piece(rig, "AerialCombatFin_" + str(side), fin_mesh,
				Vector3(side * 0.35, 0.0, 0.18), Vector3(0.0, 0.0, side * deg_to_rad(24.0)),
				Vector3.ONE, bright, ink, false)

	_records.append({
		"enemy": enemy,
		"target_mesh": target_mesh,
		"root": rig,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"phase": float(enemy.get_instance_id() % 100) * 0.071
	})
	_built_combatants += 1
	print("COMBATANT_HUMANOID_BUILT|ARCHETYPE=%s|PARTS=%d|OUTLINES=%d" % [
		archetype, _built_parts, _built_outlines
	])

func _animate_targets() -> void:
	for record in _records:
		var enemy_node := _resolve_live_node3d(record.get("enemy"))
		var rig := _resolve_live_node3d(record.get("root"))
		if enemy_node == null or not enemy_node is CharacterBody3D or rig == null:
			continue
		var enemy := enemy_node as CharacterBody3D
		if enemy.is_queued_for_deletion() or rig.is_queued_for_deletion():
			continue
		var proxy := _resolve_live_node3d(record.get("target_mesh")) as MeshInstance3D
		if proxy == null or proxy.is_queued_for_deletion():
			continue
		# Mirror the hidden proxy transform so archetype offsets and hit reactions remain authoritative.
		rig.transform = proxy.transform
		var left_arm := _resolve_live_node3d(record.get("left_arm"))
		var right_arm := _resolve_live_node3d(record.get("right_arm"))
		var speed := Vector2(enemy.velocity.x, enemy.velocity.z).length()
		var phase := _elapsed * 7.5 + float(record.get("phase", 0.0))
		var swing := calculate_stride(speed, phase)
		if left_arm != null and not left_arm.is_queued_for_deletion():
			left_arm.rotation.z = deg_to_rad(-12.0) + swing
		if right_arm != null and not right_arm.is_queued_for_deletion():
			right_arm.rotation.z = deg_to_rad(12.0) - swing
		var stagger := float(enemy.get("stagger_timer"))
		var recoil := clampf(stagger / 1.25, 0.0, 1.0)
		rig.position.y = proxy.position.y + sin(phase * 0.5) * 0.018 * (1.0 - recoil)
		rig.rotation = proxy.rotation
		rig.rotation.x -= 0.12 * recoil
		rig.scale = proxy.scale

func _prune_records() -> void:
	var valid_records: Array[Dictionary] = []
	for record in _records:
		var enemy_node := _resolve_live_node3d(record.get("enemy"))
		var rig := _resolve_live_node3d(record.get("root"))
		if enemy_node == null or not enemy_node is CharacterBody3D or rig == null:
			continue
		var enemy := enemy_node as CharacterBody3D
		if not enemy.is_queued_for_deletion() and not rig.is_queued_for_deletion():
			valid_records.append(record)
	_records = valid_records

func get_visual_telemetry() -> Dictionary:
	return {
		"combatants_built": _built_combatants,
		"parts_built": _built_parts,
		"outlines_built": _built_outlines,
		"active_records": _records.size()
	}
