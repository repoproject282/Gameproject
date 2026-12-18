extends Node
## Adds lightweight comic armour, animated stabiliser fins and material separation to the procedural hero.
## Attachments are parented to existing animated body pieces; this deliberately avoids pretending the placeholder is a skinned production rig.

const ComicToonShader = preload("res://materials/comic_toon.gdshader")
const ComicOutlineShader = preload("res://materials/comic_outline.gdshader")

var _hero: CharacterBody3D
var _visual_root: Node3D
var _fin_root: Node3D
var _elapsed := 0.0
var _detail_count := 0
var _outline_count := 0
var _energy_material: ShaderMaterial
var _smoothed_bank := 0.0
var _boost_trails: Array[CPUParticles3D] = []

func configure(owner: CharacterBody3D) -> void:
	_hero = owner
	call_deferred("_build_enhancements")

func ensure_built_for_capture() -> bool:
	# Capture-only synchronous handoff: avoid measuring the hero before its deferred armour build completes.
	if _visual_root == null or not is_instance_valid(_visual_root) or _visual_root.get_node_or_null("HeroDetailArmour") == null:
		_build_enhancements()
	return _visual_root != null and is_instance_valid(_visual_root) \
		and _visual_root.get_node_or_null("HeroDetailArmour") != null \
		and _detail_count >= 20 and _outline_count == _detail_count

func _toon_material(base: Color, rim: Color, roughness: float, metallic: float, glow: float = 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ComicToonShader
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("rim_color", rim)
	material.set_shader_parameter("rim_strength", 0.24 + glow * 0.2)
	material.set_shader_parameter("comic_dot_strength", 0.09)
	material.set_shader_parameter("comic_hatch_strength", 0.055)
	material.set_shader_parameter("material_roughness", roughness)
	material.set_shader_parameter("material_metallic", metallic)
	# Enhancement armour must share the hero's existing hit-flash response, not remain visually inert.
	if _hero != null and _hero.has_method("_register_damage_visual_material"):
		_hero.call("_register_damage_visual_material", material)
	return material

func _add_piece(parent: Node3D, name: String, mesh: Mesh, local_position: Vector3, local_rotation: Vector3, material: Material, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var outline := MeshInstance3D.new()
	outline.name = name + "_Ink"
	outline.mesh = mesh
	outline.position = local_position
	outline.rotation_degrees = local_rotation
	outline.scale = scale_value * 1.075
	var ink := ShaderMaterial.new()
	ink.shader = ComicOutlineShader
	ink.set_shader_parameter("outline_color", Color(0.006, 0.012, 0.027))
	ink.set_shader_parameter("outline_width", 0.018)
	outline.material_override = ink
	outline.add_to_group("comic_outlines")
	parent.add_child(outline)

	var piece := MeshInstance3D.new()
	piece.name = name
	piece.mesh = mesh
	piece.position = local_position
	piece.rotation_degrees = local_rotation
	piece.scale = scale_value
	piece.material_override = material
	piece.add_to_group("comic_toon_surfaces")
	piece.add_to_group("hero_visual_parts")
	parent.add_child(piece)
	_detail_count += 1
	_outline_count += 1
	return piece

func _build_enhancements() -> void:
	if _hero == null or not is_instance_valid(_hero):
		push_error("HeroVisualEnhancer lost its hero owner.")
		return
	_visual_root = _hero.get_node_or_null("HeroVisualRoot") as Node3D
	if _visual_root == null:
		push_error("HeroVisualEnhancer could not resolve HeroVisualRoot.")
		return
	if _visual_root.get_node_or_null("HeroDetailArmour") != null:
		return

	var armour := _toon_material(Color(0.44, 0.035, 0.075), Color(1.0, 0.18, 0.24), 0.34, 0.58)
	var dark_metal := _toon_material(Color(0.022, 0.055, 0.105), Color(0.12, 0.58, 0.92), 0.28, 0.82)
	var energy := _toon_material(Color(0.035, 0.50, 0.76), Color(0.22, 0.95, 1.0), 0.24, 0.38, 0.7)
	_energy_material = energy
	var gold := _toon_material(Color(0.92, 0.48, 0.08), Color(1.0, 0.85, 0.28), 0.32, 0.62, 0.2)
	var created_root := Node3D.new()
	created_root.name = "HeroDetailArmour"
	_visual_root.add_child(created_root)

	# 1) Layered torso armour and segmented abdominal ribs improve the hero's read at gameplay distance.
	var torso := _visual_root.get_node_or_null("HeroBody") as MeshInstance3D
	if torso != null:
		var chest := BoxMesh.new()
		chest.size = Vector3(0.54, 0.52, 0.105)
		_add_piece(torso, "HeroChestPlate", chest, Vector3(0.0, 0.06, -0.355), Vector3.ZERO, dark_metal)
		var crest := PrismMesh.new()
		crest.size = Vector3(0.20, 0.30, 0.11)
		_add_piece(torso, "HeroArmourCrest", crest, Vector3(0.0, 0.06, -0.425), Vector3(0.0, 0.0, 0.0), gold)
		var collar := BoxMesh.new()
		collar.size = Vector3(0.68, 0.10, 0.13)
		_add_piece(torso, "HeroCollarGuard", collar, Vector3(0.0, 0.30, -0.30), Vector3.ZERO, armour)
		var spine := BoxMesh.new()
		spine.size = Vector3(0.18, 0.58, 0.08)
		_add_piece(torso, "HeroSpineEmitter", spine, Vector3(0.0, 0.02, 0.24), Vector3.ZERO, energy)
		var rib_mesh := BoxMesh.new()
		rib_mesh.size = Vector3(0.40, 0.075, 0.075)
		for index in range(3):
			_add_piece(torso, "HeroCoreRib_%02d" % index, rib_mesh, Vector3(0.0, -0.17 - float(index) * 0.13, -0.365), Vector3.ZERO, armour)

	# 2) Shoulder caps, forearm shields, shin guards and boot spurs follow existing procedural limb animation.
	for side in [-1.0, 1.0]:
		var suffix := str(side)
		var shoulder := _find_bilateral_part("HeroShoulder", side)
		if shoulder != null:
			var cap := SphereMesh.new()
			cap.radius = 0.255
			cap.height = 0.30
			_add_piece(shoulder, "HeroShoulderGuard_" + suffix, cap, Vector3(0.0, 0.0, -0.06), Vector3(0.0, 0.0, side * -8.0), armour, Vector3(1.0, 0.82, 0.72))
		var forearm := _find_bilateral_part("HeroForearm", side)
		if forearm != null:
			var bracer := BoxMesh.new()
			bracer.size = Vector3(0.265, 0.34, 0.12)
			_add_piece(forearm, "HeroForearmGuard_" + suffix, bracer, Vector3(0.0, 0.0, -0.135), Vector3.ZERO, dark_metal)
			var strip := BoxMesh.new()
			strip.size = Vector3(0.055, 0.24, 0.025)
			_add_piece(forearm, "HeroForearmEnergy_" + suffix, strip, Vector3(0.0, 0.0, -0.205), Vector3.ZERO, energy)
		var shin := _find_bilateral_part("HeroShin", side)
		if shin != null:
			var greave := BoxMesh.new()
			greave.size = Vector3(0.25, 0.38, 0.105)
			_add_piece(shin, "HeroShinGuard_" + suffix, greave, Vector3(0.0, 0.02, -0.13), Vector3.ZERO, armour)
		var boot := _find_bilateral_part("HeroBoot", side)
		if boot != null:
			var toe := BoxMesh.new()
			toe.size = Vector3(0.29, 0.09, 0.16)
			_add_piece(boot, "HeroBootToeArmour_" + suffix, toe, Vector3(0.0, 0.045, -0.22), Vector3.ZERO, gold)

	# 2b) Tailored suit panel pass: add restrained layered seams to break up the mannequin-like silhouette.
	var torso_root := _visual_root.get_node_or_null("HeroBody") as MeshInstance3D
	if torso_root != null:
		var flank_panel := BoxMesh.new()
		flank_panel.size = Vector3(0.105, 0.34, 0.075)
		var clavicle_panel := BoxMesh.new()
		clavicle_panel.size = Vector3(0.23, 0.075, 0.085)
		var core_plate := BoxMesh.new()
		core_plate.size = Vector3(0.15, 0.075, 0.065)
		for side in [-1.0, 1.0]:
			_add_piece(torso_root, "HeroSuitFlankPanel_" + str(side), flank_panel, Vector3(side * 0.255, -0.015, -0.345), Vector3(0.0, 0.0, side * -7.0), dark_metal)
			_add_piece(torso_root, "HeroClavicleTrim_" + str(side), clavicle_panel, Vector3(side * 0.17, 0.255, -0.355), Vector3(0.0, 0.0, side * 12.0), armour)
			_add_piece(torso_root, "HeroCoreSidePlate_" + str(side), core_plate, Vector3(side * 0.12, -0.265, -0.36), Vector3(0.0, 0.0, side * -5.0), gold)
			var upper_arm := _find_bilateral_part("HeroUpperArm", side)
			if upper_arm != null:
				var bicep_panel := BoxMesh.new()
				bicep_panel.size = Vector3(0.22, 0.31, 0.075)
				var bicep_seam := BoxMesh.new()
				bicep_seam.size = Vector3(0.045, 0.24, 0.035)
				_add_piece(upper_arm, "HeroBicepArmour_" + str(side), bicep_panel, Vector3(0.0, 0.015, -0.145), Vector3.ZERO, dark_metal)
				_add_piece(upper_arm, "HeroBicepSeam_" + str(side), bicep_seam, Vector3(side * -0.055, 0.015, -0.19), Vector3.ZERO, energy)
			var thigh := _find_bilateral_part("HeroThigh", side)
			if thigh != null:
				var thigh_panel := BoxMesh.new()
				thigh_panel.size = Vector3(0.23, 0.38, 0.075)
				var thigh_seam := BoxMesh.new()
				thigh_seam.size = Vector3(0.045, 0.29, 0.035)
				_add_piece(thigh, "HeroThighArmourPanel_" + str(side), thigh_panel, Vector3(0.0, 0.0, -0.17), Vector3.ZERO, armour)
				_add_piece(thigh, "HeroThighEnergySeam_" + str(side), thigh_seam, Vector3(side * -0.055, 0.0, -0.215), Vector3.ZERO, energy)
			var shin := _find_bilateral_part("HeroShin", side)
			if shin != null:
				var shin_panel := BoxMesh.new()
				shin_panel.size = Vector3(0.20, 0.34, 0.07)
				var shin_ridge := BoxMesh.new()
				shin_ridge.size = Vector3(0.045, 0.26, 0.035)
				_add_piece(shin, "HeroShinArmourPanel_" + str(side), shin_panel, Vector3(0.0, 0.015, -0.17), Vector3.ZERO, dark_metal)
				_add_piece(shin, "HeroShinEnergyRidge_" + str(side), shin_ridge, Vector3(0.0, 0.015, -0.215), Vector3.ZERO, gold)

	# 3) Twin back stabilisers add a distinctive flight silhouette; they flex subtly with lift and bank.
	var body_root := _visual_root.get_node_or_null("HeroBody") as Node3D
	if body_root != null:
		_fin_root = Node3D.new()
		_fin_root.name = "HeroFlightStabilisers"
		_fin_root.position = Vector3(0.0, 0.03, 0.19)
		body_root.add_child(_fin_root)
		var fin_mesh := PrismMesh.new()
		fin_mesh.size = Vector3(0.24, 0.68, 0.16)
		for side in [-1.0, 1.0]:
			_add_piece(_fin_root, "HeroFlightFin_" + str(side), fin_mesh, Vector3(side * 0.40, 0.02, 0.02), Vector3(0.0, 0.0, side * -18.0), energy, Vector3(0.88, 1.0, 0.66))
			var fin_edge := BoxMesh.new()
			fin_edge.size = Vector3(0.055, 0.52, 0.035)
			_add_piece(_fin_root, "HeroFlightFinEdge_" + str(side), fin_edge, Vector3(side * 0.42, 0.02, -0.07), Vector3(0.0, 0.0, side * -18.0), gold)

	_build_boost_trails(Color(0.035, 0.50, 0.76))
	var hero_surface_count := 0
	var hero_outline_count := 0
	for surface_value in get_tree().get_nodes_in_group("comic_toon_surfaces"):
		if surface_value is Node and _visual_root.is_ancestor_of(surface_value):
			hero_surface_count += 1
	for outline_value in get_tree().get_nodes_in_group("comic_outlines"):
		if outline_value is Node and _visual_root.is_ancestor_of(outline_value):
			hero_outline_count += 1
	var paired_groups := hero_surface_count == hero_outline_count
	var damage_materials_ready := false
	if _hero.has_method("get_visual_damage_telemetry"):
		var damage_telemetry: Variant = _hero.call("get_visual_damage_telemetry")
		if typeof(damage_telemetry) == TYPE_DICTIONARY:
			damage_materials_ready = bool(damage_telemetry.get("uniforms_match", false)) and int(damage_telemetry.get("material_count", 0)) >= 4
	var passed := _detail_count >= 20 and _outline_count == _detail_count and paired_groups and damage_materials_ready
	print("HERO_DETAIL_ARMOUR_CHECK=%s|DETAIL_MESHES=%d|MATCHING_OUTLINES=%d|DAMAGE_REACTIVE_MATERIALS=%s" % [
		"PASS" if passed else "FAIL", _detail_count, _outline_count, "PASS" if damage_materials_ready else "FAIL"
	])
	if not passed:
		push_error("Hero detail armour failed its paired toon-surface/outline checks.")

func _find_bilateral_part(prefix: String, side: float) -> MeshInstance3D:
	# HeroController creates left then right parts as direct HeroVisualRoot children.
	# Filter by the gameplay-part group so their paired ink shells are never selected.
	var matches: Array[MeshInstance3D] = []
	for child in _visual_root.get_children():
		if child is MeshInstance3D and child.is_in_group("hero_visual_parts") and str(child.name).begins_with(prefix + "_"):
			matches.append(child as MeshInstance3D)
	if matches.size() < 2:
		return null
	return matches[0] if side < 0.0 else matches[1]

func _process(delta: float) -> void:
	if _fin_root == null or not is_instance_valid(_fin_root) or _hero == null or not is_instance_valid(_hero):
		return
	if not _hero.is_visible_in_tree():
		return
	var safe_delta := clampf(delta, 0.0, 0.10)
	_elapsed += safe_delta
	var speed := Vector2(_hero.velocity.x, _hero.velocity.z).length()
	var base_speed := maxf(float(_hero.get("flight_speed")), 1.0)
	var flight_ratio := clampf(speed / base_speed, 0.0, 1.0)
	var flying := bool(_hero.get("flying"))
	var boosting := flying and bool(_hero.get("boost_active")) and speed >= base_speed * 0.65
	for trail in _boost_trails:
		if trail != null and is_instance_valid(trail) and trail.emitting != boosting:
			trail.emitting = boosting
	var damage_strength := 0.0
	if _hero.has_method("get_visual_damage_telemetry"):
		var telemetry: Variant = _hero.call("get_visual_damage_telemetry")
		if typeof(telemetry) == TYPE_DICTIONARY:
			damage_strength = clampf(float(telemetry.get("flash_strength", 0.0)), 0.0, 1.0)
	var spread := 0.04 + (0.16 if flying else 0.0) + flight_ratio * 0.12
	var bank_value := float(_hero.get("flight_bank_angle")) if flying else 0.0
	_smoothed_bank = lerpf(_smoothed_bank, clampf(bank_value, -0.48, 0.48), 1.0 - exp(-8.0 * safe_delta))
	var vertical_velocity := clampf(float(_hero.velocity.y) / 24.0, -1.0, 1.0) if flying else 0.0
	var idle_flex := sin(_elapsed * (7.0 if flying else 2.2)) * spread * 5.0
	# Stabilisers react to real bank, climb/dive and hit feedback; the pose remains deliberately subtle.
	var target_roll := idle_flex + rad_to_deg(_smoothed_bank) * 0.28 + damage_strength * 2.5
	var target_pitch := sin(_elapsed * 4.0) * spread * 2.2 - vertical_velocity * 3.2
	_fin_root.rotation_degrees.z = lerpf(_fin_root.rotation_degrees.z, target_roll, 1.0 - exp(-10.0 * safe_delta))
	_fin_root.rotation_degrees.x = lerpf(_fin_root.rotation_degrees.x, target_pitch, 1.0 - exp(-8.0 * safe_delta))
	if _energy_material != null:
		_energy_material.set_shader_parameter("rim_strength", 0.38 + damage_strength * 0.42 + (0.16 if boosting else 0.0))

func _build_boost_trails(energy: Color) -> void:
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.045
	particle_mesh.height = 0.09
	particle_mesh.radial_segments = 6
	particle_mesh.rings = 4
	var particle_material := StandardMaterial3D.new()
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_material.vertex_color_use_as_albedo = true
	particle_material.albedo_color = Color(energy.r, energy.g, energy.b, 0.82)
	particle_material.emission_enabled = true
	particle_material.emission = energy
	particle_material.emission_energy_multiplier = 1.25

	var trail_parents: Array[Node3D] = []
	if _fin_root != null:
		trail_parents.append(_fin_root)
	for side in [-1.0, 1.0]:
		var forearm := _find_bilateral_part("HeroForearm", side)
		if forearm != null:
			trail_parents.append(forearm)
	for index in range(trail_parents.size()):
		var particles := CPUParticles3D.new()
		particles.name = "HeroBoostExhaust_%02d" % index
		particles.amount = 16
		particles.lifetime = 0.30
		particles.emitting = false
		particles.local_coords = false
		particles.explosiveness = 0.0
		particles.randomness = 0.16
		particles.position = Vector3(0.0, 0.0, 0.18) if index == 0 else Vector3(0.0, 0.0, 0.22)
		# CPUParticles3D exposes simulation parameters directly; ParticleProcessMaterial belongs to GPUParticles3D.
		particles.direction = Vector3(0.0, 0.0, 1.0)
		particles.spread = 11.0
		particles.initial_velocity_min = 5.0
		particles.initial_velocity_max = 9.0
		particles.gravity = Vector3.ZERO
		particles.scale_amount_min = 0.035
		particles.scale_amount_max = 0.085
		particles.color = energy
		particles.mesh = particle_mesh
		particles.material_override = particle_material
		particles.visibility_aabb = AABB(Vector3(-0.6, -0.6, -0.6), Vector3(1.2, 1.2, 4.2))
		trail_parents[index].add_child(particles)
		_boost_trails.append(particles)
	print("HERO_BOOST_TRAILS_READY=%d|PARTICLES_PER_STREAM=16" % _boost_trails.size())
