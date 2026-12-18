extends CharacterBody3D
signal health_changed(value: float)

const ComicToonShader = preload("res://materials/comic_toon.gdshader")
const ComicOutlineShader = preload("res://materials/comic_outline.gdshader")
const CombatSystem = preload("res://scripts/combat_system.gd")
const SkinUnlockSystem = preload("res://scripts/skin_unlock_system.gd")

@export var ground_speed := 9.0
@export var flight_speed := 26.0
@export var flight_vertical_speed := 14.0
@export var flight_vertical_acceleration := 30.0
@export var flight_vertical_drag := 18.0
@export var flight_acceleration := 17.0
@export var flight_turn_rate := 1.75
@export var flight_drag := 2.8
@export var flight_brake_drag := 15.0
@export var flight_lift_ratio := 0.24
@export var boost_multiplier := 2.15
@export var acceleration := 32.0
@export var ground_deceleration := 38.0
@export var ground_air_control := 10.0
@export var maximum_bank_angle := 0.48
@export var gravity := 24.0
@export var power_radius := 8.0
@export var power_damage := 35.0

var health := 100.0
@export var jump_velocity := 9.5
var flying := false
var attack_cooldown := 0.0
var power_cooldown := 0.0
var camera: Camera3D
var animated_parts: Dictionary = {}
var animation_clock := 0.0
var combat: Node
var visual_root: Node3D
var camera_pivot: Node3D
var flight_bank_angle := 0.0
var _previous_boost_active := false
var _charge_input_active := false
@export var controller_look_sensitivity := 2.4
@export var controller_aim_fov := 62.0
var flight_lift_force := 0.0
var boost_active := false
var skin_system: Node
var skin_effect_root: Node3D
var skin_effect_spin := 0.0
var combat_pose_timer := 0.0
var combat_pose_kind := "light"
var combat_pose_intensity := 0.0
const DAMAGE_VISUAL_DURATION := 0.42
var damage_flash_timer := 0.0
var damage_flash_strength := 0.0
var damage_visual_materials: Array[ShaderMaterial] = []

func _ready() -> void:
	add_to_group("player")
	combat = CombatSystem.new()
	combat.name = "CombatSystem"
	add_child(combat)
	combat.configure(self)
	floor_snap_length = 0.35
	visual_root = Node3D.new()
	visual_root.name = "HeroVisualRoot"
	add_child(visual_root)
	_build_hero_visual()
	skin_system = SkinUnlockSystem.new()
	skin_system.name = "SkinUnlockSystem"
	add_child(skin_system)
	skin_system.configure(self)

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 2.35
	collision.shape = shape
	collision.position.y = 1.17
	add_child(collision)

	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	camera_pivot.position.y = 1.55
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.position = Vector3(0, 2.0, 7.5)
	camera.rotation_degrees = Vector3(-12, 0, 0)
	camera.fov = 76
	camera.current = true
	camera_pivot.add_child(camera)
	_create_boost_trails()

func _create_boost_trails() -> void:
	var trails := GPUParticles3D.new()
	trails.name = "BoostSpeedTrails"
	trails.amount = 24
	trails.lifetime = 0.42
	trails.emitting = false
	trails.position = Vector3(0.0, 0.62, 0.48)
	trails.local_coords = false

	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 0.0, 1.0)
	process.spread = 14.0
	process.initial_velocity_min = 2.0
	process.initial_velocity_max = 5.0
	process.gravity = Vector3.ZERO
	process.scale_min = 0.72
	process.scale_max = 1.0
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 1.0))
	scale_curve.add_point(Vector2(0.55, 0.58))
	scale_curve.add_point(Vector2(1.0, 0.0))
	var scale_texture := CurveTexture.new()
	scale_texture.curve = scale_curve
	process.scale_curve = scale_texture
	var alpha_gradient := Gradient.new()
	alpha_gradient.set_color(0, Color(0.28, 0.82, 1.0, 0.68))
	alpha_gradient.add_point(0.58, Color(0.12, 0.58, 1.0, 0.30))
	alpha_gradient.add_point(1.0, Color(0.08, 0.36, 0.92, 0.0))
	var alpha_ramp := GradientTexture1D.new()
	alpha_ramp.gradient = alpha_gradient
	process.color_ramp = alpha_ramp
	process.color = Color(0.42, 0.88, 1.0, 0.72)
	trails.process_material = process

	var radial_gradient := Gradient.new()
	radial_gradient.set_color(0, Color(0.30, 0.70, 1.0, 0.42))
	radial_gradient.add_point(0.32, Color(0.18, 0.62, 1.0, 0.24))
	radial_gradient.add_point(0.65, Color(0.10, 0.48, 1.0, 0.0))
	radial_gradient.add_point(1.0, Color(0.06, 0.30, 0.88, 0.0))
	var soft_texture := GradientTexture2D.new()
	soft_texture.gradient = radial_gradient
	soft_texture.fill = GradientTexture2D.FILL_RADIAL
	soft_texture.fill_from = Vector2(0.5, 0.5)
	soft_texture.fill_to = Vector2(0.5, 0.0)
	soft_texture.width = 64
	soft_texture.height = 64

	var particle_mesh := QuadMesh.new()
	particle_mesh.size = Vector2(0.34, 0.34)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_repeat = false
	material.next_pass = null
	material.albedo_texture = soft_texture
	material.albedo_color = Color(0.42, 0.88, 1.0, 0.78)
	particle_mesh.material = material
	trails.draw_pass_1 = particle_mesh
	# Keep the texture-masked surface material on the QuadMesh only; a particle-level
	# override can bypass the intended per-quad texture state on some render paths.
	trails.material_override = null
	add_child(trails)
	print("HERO_BOOST_TRAILS_READY=1|PARTICLES_PER_STREAM=%d|TOTAL_PARTICLES=%d|WORLD_SPACE=true" % [trails.amount, trails.amount])

func _build_hero_visual() -> void:
	# Original hero identity: cobalt flight suit, crimson armour accents,
	# cyan energy visor and a gold four-point chest crest.
	var suit := _make_hero_material(Color(0.055, 0.16, 0.48), Color(0.12, 0.48, 1.0))
	var armour := _make_hero_material(Color(0.62, 0.045, 0.085), Color(1.0, 0.20, 0.22))
	var dark := _make_hero_material(Color(0.018, 0.035, 0.085), Color(0.08, 0.22, 0.42))
	var energy := _make_hero_material(Color(0.12, 0.82, 1.0), Color(0.45, 1.0, 1.0))
	var gold := _make_hero_material(Color(1.0, 0.62, 0.08), Color(1.0, 0.88, 0.32))
	var ink := ShaderMaterial.new()
	ink.shader = ComicOutlineShader
	ink.set_shader_parameter("outline_color", Color(0.008, 0.012, 0.028))
	ink.set_shader_parameter("outline_width", 0.032)

	var torso := CapsuleMesh.new()
	torso.radius = 0.42
	torso.height = 1.12
	_add_hero_piece("HeroBody", torso, Vector3(0, 1.56, 0), Vector3.ONE, suit, ink)

	var pelvis := CapsuleMesh.new()
	pelvis.radius = 0.32
	pelvis.height = 0.55
	_add_hero_piece("HeroPelvis", pelvis, Vector3(0, 1.02, 0), Vector3.ONE, dark, ink)

	var head := SphereMesh.new()
	head.radius = 0.29
	head.height = 0.58
	_add_hero_piece("HeroHead", head, Vector3(0, 2.34, 0), Vector3(1.0, 1.08, 0.92), dark, ink)

	var visor := BoxMesh.new()
	visor.size = Vector3(0.38, 0.095, 0.055)
	_add_hero_piece("HeroEnergyVisor", visor, Vector3(0, 2.37, -0.255), Vector3.ONE, energy, ink)

	for side in [-1.0, 1.0]:
		var shoulder := SphereMesh.new()
		shoulder.radius = 0.235
		shoulder.height = 0.40
		_add_hero_piece("HeroShoulder_%s" % str(side), shoulder, Vector3(side * 0.53, 1.88, 0), Vector3(1.0, 0.88, 1.0), armour, ink)

		var upper_arm := CapsuleMesh.new()
		upper_arm.radius = 0.155
		upper_arm.height = 0.72
		_add_hero_piece("HeroUpperArm_%s" % str(side), upper_arm, Vector3(side * 0.62, 1.48, 0), Vector3.ONE, suit, ink)

		var forearm := CapsuleMesh.new()
		forearm.radius = 0.145
		forearm.height = 0.62
		_add_hero_piece("HeroForearm_%s" % str(side), forearm, Vector3(side * 0.68, 0.96, -0.015), Vector3.ONE, armour, ink)

		var glove := SphereMesh.new()
		glove.radius = 0.17
		glove.height = 0.30
		_add_hero_piece("HeroGlove_%s" % str(side), glove, Vector3(side * 0.69, 0.61, -0.025), Vector3.ONE, dark, ink)

		var thigh := CapsuleMesh.new()
		thigh.radius = 0.205
		thigh.height = 0.72
		_add_hero_piece("HeroThigh_%s" % str(side), thigh, Vector3(side * 0.225, 0.68, 0), Vector3.ONE, suit, ink)

		var shin := CapsuleMesh.new()
		shin.radius = 0.16
		shin.height = 0.66
		_add_hero_piece("HeroShin_%s" % str(side), shin, Vector3(side * 0.225, 0.22, -0.015), Vector3.ONE, dark, ink)

		var boot := BoxMesh.new()
		boot.size = Vector3(0.39, 0.22, 0.58)
		_add_hero_piece("HeroBoot_%s" % str(side), boot, Vector3(side * 0.225, 0.10, -0.10), Vector3.ONE, armour, ink)

	var belt := BoxMesh.new()
	belt.size = Vector3(0.60, 0.13, 0.43)
	_add_hero_piece("HeroBelt", belt, Vector3(0, 1.17, -0.015), Vector3.ONE, armour, ink)

	var crest := BoxMesh.new()
	crest.size = Vector3(0.19, 0.19, 0.065)
	_add_hero_piece("HeroChestCrest", crest, Vector3(0, 1.72, -0.405), Vector3.ONE, gold, ink, Vector3(0, 0, 45))

	var crest_bar := BoxMesh.new()
	crest_bar.size = Vector3(0.34, 0.045, 0.055)
	_add_hero_piece("HeroChestCrestBar", crest_bar, Vector3(0, 1.72, -0.42), Vector3.ONE, gold, ink)

	# Layered chest and shoulder anatomy adds a more sculpted silhouette without
	# increasing the collision footprint or requiring imported rigged assets.
	var chest_plate := SphereMesh.new()
	chest_plate.radius = 0.34
	chest_plate.height = 0.42
	_add_hero_piece("HeroChestPlate", chest_plate, Vector3(0, 1.70, -0.34), Vector3(1.16, 0.72, 0.30), armour, ink)
	var collar := BoxMesh.new()
	collar.size = Vector3(0.56, 0.14, 0.42)
	_add_hero_piece("HeroSuitCollar", collar, Vector3(0, 2.02, -0.02), Vector3.ONE, dark, ink)
	var neck := CylinderMesh.new()
	neck.top_radius = 0.16
	neck.bottom_radius = 0.19
	neck.height = 0.24
	_add_hero_piece("HeroNeck", neck, Vector3(0, 2.16, 0.0), Vector3.ONE, suit, ink)
	for side in [-1.0, 1.0]:
		var ear := SphereMesh.new()
		ear.radius = 0.075
		ear.height = 0.13
		_add_hero_piece("HeroEar_%s" % str(side), ear, Vector3(side * 0.27, 2.34, 0.0), Vector3(0.75, 1.0, 0.75), dark, ink)
		var gauntlet_plate := BoxMesh.new()
		gauntlet_plate.size = Vector3(0.24, 0.22, 0.08)
		_add_hero_piece("HeroGauntletPlate_%s" % str(side), gauntlet_plate, Vector3(side * 0.68, 0.96, -0.13), Vector3.ONE, gold, ink)
		var knee_guard := SphereMesh.new()
		knee_guard.radius = 0.19
		knee_guard.height = 0.24
		_add_hero_piece("HeroKneeGuard_%s" % str(side), knee_guard, Vector3(side * 0.225, 0.55, -0.14), Vector3(1.0, 0.72, 0.38), armour, ink)
		var boot_sole := BoxMesh.new()
		boot_sole.size = Vector3(0.42, 0.07, 0.62)
		_add_hero_piece("HeroBootSole_%s" % str(side), boot_sole, Vector3(side * 0.225, 0.015, -0.10), Vector3.ONE, dark, ink)
		var side_rib := BoxMesh.new()
		side_rib.size = Vector3(0.11, 0.30, 0.16)
		_add_hero_piece("HeroRibArmour_%s" % str(side), side_rib, Vector3(side * 0.34, 1.43, -0.22), Vector3.ONE, gold, ink)
		var cheek_guard := SphereMesh.new()
		cheek_guard.radius = 0.105
		cheek_guard.height = 0.16
		_add_hero_piece("HeroCheekGuard_%s" % str(side), cheek_guard, Vector3(side * 0.19, 2.27, -0.25), Vector3(1.0, 0.85, 0.45), armour, ink)
		var jaw_trim := BoxMesh.new()
		jaw_trim.size = Vector3(0.14, 0.16, 0.06)
		_add_hero_piece("HeroJawTrim_%s" % str(side), jaw_trim, Vector3(side * 0.13, 2.20, -0.27), Vector3.ONE, dark, ink)
	var brow_plate := BoxMesh.new()
	brow_plate.size = Vector3(0.46, 0.07, 0.065)
	_add_hero_piece("HeroBrowPlate", brow_plate, Vector3(0, 2.49, -0.235), Vector3.ONE, dark, ink)
	var chin_guard := SphereMesh.new()
	chin_guard.radius = 0.17
	chin_guard.height = 0.12
	_add_hero_piece("HeroChinGuard", chin_guard, Vector3(0, 2.18, -0.24), Vector3(1.0, 0.65, 0.32), armour, ink)
	for plate_index in range(2):
		var abdominal_plate := SphereMesh.new()
		abdominal_plate.radius = 0.23
		abdominal_plate.height = 0.17
		_add_hero_piece("HeroAbdominalPlate_%02d" % plate_index, abdominal_plate, Vector3(0, 1.46 - float(plate_index) * 0.16, -0.36), Vector3(1.42, 0.78, 0.24), dark, ink)
	# Sculpted chest panels and layered shoulder shells make the upper-body
	# silhouette read clearly at gameplay camera distance.
	for side in [-1.0, 1.0]:
		var pectoral_panel := SphereMesh.new()
		pectoral_panel.radius = 0.22
		pectoral_panel.height = 0.25
		_add_hero_piece("HeroPectoralPanel_%s" % str(side), pectoral_panel, Vector3(side * 0.17, 1.73, -0.405), Vector3(1.18, 0.78, 0.28), suit, ink)
		var shoulder_shell := BoxMesh.new()
		shoulder_shell.size = Vector3(0.25, 0.17, 0.085)
		_add_hero_piece("HeroShoulderShell_%s" % str(side), shoulder_shell, Vector3(side * 0.53, 1.92, -0.17), Vector3.ONE, dark, ink)
		# Three restrained knuckle ridges give the gauntlets a defined hand shape.
		var knuckle_guard := BoxMesh.new()
		knuckle_guard.size = Vector3(0.25, 0.085, 0.075)
		_add_hero_piece("HeroKnuckleGuard_%s" % str(side), knuckle_guard, Vector3(side * 0.69, 0.66, -0.17), Vector3.ONE, gold, ink)
		for finger_index in range(3):
			var finger_ridge := BoxMesh.new()
			finger_ridge.size = Vector3(0.045, 0.075, 0.055)
			var finger_offset := (float(finger_index) - 1.0) * 0.075
			_add_hero_piece("HeroFingerRidge_%s_%d" % [str(side), finger_index], finger_ridge, Vector3(side * 0.69 + finger_offset, 0.55, -0.17), Vector3.ONE, dark, ink)

func _make_hero_material(base_color: Color, rim_color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ComicToonShader
	material.set_shader_parameter("base_color", base_color)
	material.set_shader_parameter("rim_color", rim_color)
	material.set_shader_parameter("rim_strength", 0.20)
	material.set_shader_parameter("use_albedo_texture", true)
	material.set_shader_parameter("use_normal_texture", true)
	material.set_shader_parameter("albedo_texture", load("res://materials/textures/hero_fabric_albedo.svg"))
	material.set_shader_parameter("normal_texture", load("res://materials/textures/hero_fabric_normal.svg"))
	material.set_shader_parameter("texture_scale", Vector2(2.5, 2.5))
	return material

func _add_hero_piece(piece_name: String, mesh: Mesh, piece_position: Vector3, piece_scale: Vector3, material: Material, outline_material: Material, piece_rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var outline := MeshInstance3D.new()
	outline.name = "HeroInkOutline" if piece_name == "HeroBody" else piece_name + "Ink"
	outline.mesh = mesh
	outline.material_override = outline_material
	outline.position = piece_position
	outline.rotation_degrees = piece_rotation
	outline.scale = piece_scale * Vector3(1.045, 1.04, 1.045)
	outline.add_to_group("comic_outlines")
	visual_root.add_child(outline)

	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.material_override = material
	_register_damage_visual_material(material)
	piece.position = piece_position
	piece.rotation_degrees = piece_rotation
	piece.scale = piece_scale
	piece.add_to_group("comic_toon_surfaces")
	piece.add_to_group("hero_visual_parts")
	if piece_name.begins_with("HeroUpperArm_") or piece_name.begins_with("HeroForearm_") or piece_name.begins_with("HeroThigh_") or piece_name.begins_with("HeroShin_"):
		animated_parts[piece_name] = piece
	visual_root.add_child(piece)
	return piece

func _process(delta: float) -> void:
	animation_clock += delta
	if skin_effect_root != null:
		skin_effect_root.rotation.y += delta * skin_effect_spin
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var boost_trails := get_node_or_null("BoostSpeedTrails") as GPUParticles3D
	if boost_trails != null:
		boost_trails.emitting = flying and boost_active
	var movement_ratio := clampf(horizontal_speed / maxf(ground_speed, 0.01), 0.0, 1.0)
	var stride := sin(animation_clock * 11.0) * movement_ratio * 24.0
	combat_pose_timer = maxf(0.0, combat_pose_timer - delta)
	if damage_flash_timer > 0.0:
		damage_flash_timer = maxf(0.0, damage_flash_timer - delta)
	var next_damage_strength := calculate_damage_visual_strength(damage_flash_timer)
	if absf(next_damage_strength - damage_flash_strength) >= 0.02 or (is_zero_approx(damage_flash_timer) and damage_flash_strength > 0.0):
		damage_flash_strength = next_damage_strength
		_apply_damage_visual_strength(damage_flash_strength)
	var combat_pose_weight := clampf(combat_pose_timer / 0.34, 0.0, 1.0) * combat_pose_intensity
	var combat_pose_pulse := sin((1.0 - combat_pose_timer / 0.34) * PI)
	for side in [-1.0, 1.0]:
		var upper_arm: MeshInstance3D = animated_parts.get("HeroUpperArm_%s" % str(side))
		var forearm: MeshInstance3D = animated_parts.get("HeroForearm_%s" % str(side))
		var thigh: MeshInstance3D = animated_parts.get("HeroThigh_%s" % str(side))
		var shin: MeshInstance3D = animated_parts.get("HeroShin_%s" % str(side))
		if upper_arm != null:
			var arm_pose := Vector3(stride * side, 0.0, side * (72.0 if flying else 7.0))
			if combat_pose_timer > 0.0 and not flying:
				var punch_angle := -104.0 if combat_pose_kind == "geyser" else (-78.0 if combat_pose_kind in ["heavy", "finisher"] else (-58.0 if combat_pose_kind == "medium" else (-48.0 if combat_pose_kind in ["air_juggle", "dash_cancel"] or (combat_pose_kind == "light" and side == 1.0) else 18.0)))
				var sweep_angle: float = 34.0 * side
				var target_z := punch_angle if combat_pose_kind != "sweep" else sweep_angle
				arm_pose.z = lerpf(arm_pose.z, target_z, combat_pose_weight)
				arm_pose.x += (18.0 if combat_pose_kind == "heavy" else 10.0) * combat_pose_pulse * combat_pose_weight
			upper_arm.rotation_degrees = upper_arm.rotation_degrees.lerp(arm_pose, clampf(delta * 14.0, 0.0, 1.0))
		if forearm != null:
			var forearm_pose := Vector3(stride * side * 0.45, 0.0, side * (84.0 if flying else 10.0))
			if combat_pose_timer > 0.0 and not flying:
				forearm_pose.z = lerpf(forearm_pose.z, -68.0 if combat_pose_kind in ["heavy", "finisher", "geyser"] else (-52.0 if combat_pose_kind in ["air_juggle", "dash_cancel"] else -42.0), combat_pose_weight)
			forearm.rotation_degrees = forearm.rotation_degrees.lerp(forearm_pose, clampf(delta * 14.0, 0.0, 1.0))
		if thigh != null:
			var thigh_pose := Vector3(68.0 if flying else -stride * side, 0.0, 0.0)
			if combat_pose_timer > 0.0 and combat_pose_kind in ["geyser", "air_juggle", "dash_cancel"]:
				thigh_pose.x = -32.0 if combat_pose_kind == "geyser" else -18.0
			thigh.rotation_degrees = thigh.rotation_degrees.lerp(thigh_pose, clampf(delta * 8.0, 0.0, 1.0))
		if shin != null:
			var shin_pose := Vector3(54.0 if flying else maxf(0.0, stride * side) * 0.45, 0.0, 0.0)
			shin.rotation_degrees = shin.rotation_degrees.lerp(shin_pose, clampf(delta * 8.0, 0.0, 1.0))

static func calculate_damage_visual_strength(remaining_time: float, duration: float = DAMAGE_VISUAL_DURATION) -> float:
	var progress := clampf(remaining_time / maxf(duration, 0.001), 0.0, 1.0)
	return progress * progress * (3.0 - 2.0 * progress)

func _register_damage_visual_material(value: Material) -> void:
	var material := value as ShaderMaterial
	if material == null or material.shader != ComicToonShader:
		return
	if not damage_visual_materials.has(material):
		damage_visual_materials.append(material)
	material.set_shader_parameter("damage_blend", damage_flash_strength)

func _apply_damage_visual_strength(strength: float) -> void:
	var safe_strength := clampf(strength, 0.0, 1.0)
	for material in damage_visual_materials:
		if is_instance_valid(material):
			material.set_shader_parameter("damage_blend", safe_strength)

func _trigger_damage_visual_flash() -> void:
	damage_flash_timer = DAMAGE_VISUAL_DURATION
	damage_flash_strength = 1.0
	_apply_damage_visual_strength(damage_flash_strength)

func get_visual_damage_telemetry() -> Dictionary:
	var valid_material_count := 0
	var min_uniform := 1.0
	var max_uniform := 0.0
	for material in damage_visual_materials:
		if material == null or not is_instance_valid(material):
			continue
		valid_material_count += 1
		var blend := float(material.get_shader_parameter("damage_blend"))
		min_uniform = minf(min_uniform, blend)
		max_uniform = maxf(max_uniform, blend)
	return {
		"material_count": valid_material_count,
		"flash_strength": damage_flash_strength,
		"remaining_time": damage_flash_timer,
		"uniform_min": min_uniform if valid_material_count > 0 else 0.0,
		"uniform_max": max_uniform,
		"uniforms_match": valid_material_count == damage_visual_materials.size() and is_equal_approx(min_uniform, max_uniform)
	}

func play_combat_animation(kind: String, intensity: float = 1.0) -> void:
	combat_pose_kind = kind
	combat_pose_intensity = clampf(intensity, 0.0, 1.0)
	match kind:
		"light":
			combat_pose_timer = 0.34
		"medium":
			combat_pose_timer = 0.40
		"air_juggle", "dash_cancel":
			combat_pose_timer = 0.28
		"geyser":
			combat_pose_timer = 0.52
		"heavy":
			combat_pose_timer = 0.48
		_:
			combat_pose_timer = 0.56

static func calculate_flight_speed_limit(base_speed: float, multiplier: float, boosting: bool, current_speed: float) -> float:
	var safe_base_speed := maxf(base_speed, 0.0)
	if boosting:
		return safe_base_speed * maxf(multiplier, 1.0)
	# Preserve boosted momentum on release; drag and steering bring it back down.
	return maxf(safe_base_speed, maxf(current_speed, 0.0))

static func calculate_flight_target_speed(base_speed: float, multiplier: float, throttle: float, boosting: bool) -> float:
	var safe_multiplier := maxf(multiplier, 1.0) if boosting else 1.0
	return maxf(base_speed, 0.0) * safe_multiplier * clampf(throttle, 0.0, 1.0)

static func calculate_flight_dive_multiplier(vertical_speed: float, maximum_bonus: float = 0.15, full_dive_speed: float = 12.0) -> float:
	# Convert a controlled dive into horizontal momentum without unbounded speed gain.
	var safe_dive_speed := maxf(full_dive_speed, 0.01)
	var dive_ratio := clampf(-minf(vertical_speed, 0.0) / safe_dive_speed, 0.0, 1.0)
	return 1.0 + clampf(maximum_bonus, 0.0, 0.5) * dive_ratio

func _physics_process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	power_cooldown = maxf(0.0, power_cooldown - delta)
	var look_axis := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if camera_pivot != null and look_axis.length_squared() > 0.0004:
		var aim_sensitivity := lerpf(1.0, 0.58, Input.get_action_strength("aim"))
		camera_pivot.rotation.y -= look_axis.x * controller_look_sensitivity * aim_sensitivity * delta
		camera_pivot.rotation.x = clampf(camera_pivot.rotation.x - look_axis.y * controller_look_sensitivity * aim_sensitivity * delta, -0.72, 0.42)
	if camera != null:
		var aim_strength := Input.get_action_strength("aim")
		var horizontal_speed := Vector2(velocity.x, velocity.z).length()
		var speed_fov := clampf(horizontal_speed / maxf(flight_speed, 0.01), 0.0, 1.0) * 10.0
		var boost_fov := 4.0 if boost_active else 0.0
		var flight_fov := 76.0 + speed_fov + boost_fov if flying else 76.0
		var desired_fov := lerpf(flight_fov, controller_aim_fov, aim_strength)
		camera.fov = lerpf(camera.fov, desired_fov, clampf(delta * 8.0, 0.0, 1.0))
	var charge_pressed := Input.is_action_pressed("charge_attack") and not flying
	if charge_pressed and not _charge_input_active:
		_charge_input_active = combat.begin_heavy_charge()
	elif not charge_pressed and _charge_input_active:
		_charge_input_active = false
		combat.release_heavy_charge()

	if Input.is_action_just_pressed("flight_toggle"):
		flying = not flying
		if flying:
			velocity.y = maxf(velocity.y, 1.5)
		else:
			# Release anti-gravity thrust; the existing vertical momentum remains.
			flight_lift_force = 0.0

	if Input.is_action_just_pressed("jump") and is_on_floor() and not flying:
		velocity.y = jump_velocity

	var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis := camera.global_basis
	var direction := basis.x * axis.x + basis.z * axis.y
	direction.y = 0.0
	var throttle := clampf(direction.length(), 0.0, 1.0)
	direction = direction.normalized() if throttle > 0.001 else Vector3.ZERO
	boost_active = flying and Input.get_action_strength("boost") >= 0.25
	var braking := flying and Input.get_action_strength("flight_brake") >= 0.25
	if boost_active and not _previous_boost_active:
		_controller_feedback(0.10, 0.38, 0.08)
	_previous_boost_active = boost_active

	if flying:
		var horizontal := Vector3(velocity.x, 0.0, velocity.z)
		var dive_multiplier := calculate_flight_dive_multiplier(velocity.y)
		var dive_speed := flight_speed * dive_multiplier
		var speed_limit := calculate_flight_speed_limit(dive_speed, boost_multiplier, boost_active, horizontal.length())
		if throttle > 0.001:
			var thrust := flight_acceleration * (1.65 if boost_active else 1.0)
			var desired_speed := calculate_flight_target_speed(dive_speed, boost_multiplier, throttle, boost_active)
			if horizontal.length() > 1.0:
				var current_direction := Vector2(horizontal.x, horizontal.z).normalized()
				var desired_direction := Vector2(direction.x, direction.z).normalized()
				var turn_angle := current_direction.angle_to(desired_direction)
				var speed_turn_factor := clampf(1.0 - horizontal.length() / (speed_limit * 1.6), 0.28, 1.0)
				var max_turn := flight_turn_rate * speed_turn_factor * delta
				var steering_angle := clampf(turn_angle, -max_turn, max_turn)
				var steered_direction := current_direction.rotated(steering_angle)
				var current_speed := horizontal.length()
				var adjusted_speed := move_toward(current_speed, desired_speed, thrust * delta)
				horizontal = Vector3(steered_direction.x, 0.0, steered_direction.y) * adjusted_speed
			else:
				horizontal = horizontal.move_toward(direction * desired_speed, thrust * delta)
		else:
			var drag := flight_brake_drag if braking else flight_drag
			horizontal = horizontal.move_toward(Vector3.ZERO, drag * delta)
		if horizontal.length() > speed_limit:
			horizontal = horizontal.normalized() * speed_limit
		velocity.x = horizontal.x
		velocity.z = horizontal.z

		# Flight has active lift to counter gravity, but retains momentum and
		# speed-dependent lift. Vertical controls add thrust rather than teleporting.
		var speed_ratio := clampf(horizontal.length() / maxf(flight_speed, 0.01), 0.0, 1.5)
		flight_lift_force = gravity * flight_lift_ratio * speed_ratio
		var vertical_input := float(Input.is_action_pressed("ascend")) - float(Input.is_action_pressed("descend"))
		if absf(vertical_input) > 0.01:
			# Vertical controls are thrust, so a dive actively overcomes any lift
			# and upward momentum instead of waiting for a velocity target to converge.
			velocity.y += vertical_input * flight_vertical_acceleration * delta
		else:
			var lift_hover_speed := minf(1.0, flight_lift_force / maxf(gravity * flight_lift_ratio, 0.01))
			velocity.y = move_toward(velocity.y, lift_hover_speed, flight_vertical_drag * delta)
		velocity.y = clampf(velocity.y, -flight_vertical_speed * 1.25, flight_vertical_speed * 1.25)

		var turn_amount := 0.0
		if horizontal.length() > 1.0 and throttle > 0.05:
			turn_amount = horizontal.normalized().cross(direction).y
		var speed_bank := clampf(horizontal.length() / flight_speed, 0.0, 1.0)
		var target_bank := clampf(-turn_amount * maximum_bank_angle * speed_bank, -maximum_bank_angle, maximum_bank_angle)
		flight_bank_angle = move_toward(flight_bank_angle, target_bank, delta * 2.8)
	else:
		flight_lift_force = 0.0
		flight_bank_angle = move_toward(flight_bank_angle, 0.0, delta * 2.4)
		var horizontal := Vector3(velocity.x, 0.0, velocity.z)
		if throttle > 0.001:
			var target_velocity := direction * ground_speed * throttle
			var control := acceleration if is_on_floor() else ground_air_control
			horizontal = horizontal.move_toward(target_velocity, control * delta)
		else:
			var friction := ground_deceleration if is_on_floor() else flight_drag
			horizontal = horizontal.move_toward(Vector3.ZERO, friction * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z
		velocity.y -= gravity * delta

	var incoming_velocity := velocity
	move_and_slide()
	# Remove velocity into collision planes while preserving tangential travel.
	var strongest_impact := 0.0
	for collision_index in range(get_slide_collision_count()):
		var collision := get_slide_collision(collision_index)
		if collision != null:
			var normal := collision.get_normal()
			var impact_speed := maxf(0.0, -incoming_velocity.dot(normal))
			strongest_impact = maxf(strongest_impact, impact_speed)
			if velocity.dot(normal) < 0.0:
				velocity = velocity.slide(normal) * 0.82
	if flying and skin_system != null:
		skin_system.record_flight_distance(Vector2(velocity.x, velocity.z).length() * delta)
	if strongest_impact >= 8.0:
		_controller_feedback(0.18, clampf(strongest_impact / 28.0, 0.25, 0.9), 0.12)
	if is_on_floor() and not flying:
		velocity.y = 0.0
	if combat != null and is_on_floor():
		combat.notify_landing()

	var facing := Vector3(velocity.x, 0.0, velocity.z)
	if facing.length_squared() > 0.04:
		var target_yaw := atan2(-facing.x, -facing.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * (7.0 if flying else 12.0), 0.0, 1.0))
	if visual_root != null:
		var target_pitch := clampf(-velocity.y * 0.018, -0.28, 0.28) if flying else 0.0
		visual_root.rotation.x = lerp_angle(visual_root.rotation.x, target_pitch, clampf(delta * 4.0, 0.0, 1.0))
		visual_root.rotation.z = lerp_angle(visual_root.rotation.z, flight_bank_angle, clampf(delta * 7.0, 0.0, 1.0))

	if Input.is_action_just_pressed("punch"):
		combat.light_attack()
	if Input.is_action_just_pressed("heavy_attack"):
		combat.heavy_attack()
	if Input.is_action_just_pressed("dodge"):
		combat.dodge()
	if Input.is_action_just_pressed("parry"):
		combat.start_parry()
	if Input.is_action_just_pressed("air_slam"):
		combat.start_air_slam()
	if Input.is_action_just_pressed("rage_finisher"):
		combat.rage_finisher()
	if Input.is_action_just_pressed("ability_cycle"):
		combat.cycle_ability()
	if Input.is_action_just_pressed("power"):
		combat.sweep_attack()
	if Input.is_action_just_pressed("activate_ability"):
		combat.activate_ability()


func apply_skin_visuals(skin: Dictionary) -> void:
	var primary: Color = skin.get("primary", Color(0.055, 0.16, 0.48))
	var secondary: Color = skin.get("secondary", Color(0.62, 0.045, 0.085))
	var energy: Color = skin.get("energy", Color(0.12, 0.82, 1.0))
	var accent: Color = skin.get("accent", Color(1.0, 0.62, 0.08))
	var glow: float = float(skin.get("glow", 0.2))
	damage_visual_materials.clear()
	for part in visual_root.find_children("*", "MeshInstance3D", true, false):
		if not part.is_in_group("hero_visual_parts"):
			continue
		if not part is MeshInstance3D:
			continue
		var part_name: String = part.name
		var color := primary
		var rim := energy
		if part_name.contains("Shoulder") or part_name.contains("Forearm") or part_name.contains("Glove") or part_name.contains("Boot") or part_name.contains("Belt"):
			color = secondary
		elif part_name.contains("Visor"):
			color = energy
		elif part_name.contains("Crest"):
			color = accent
		part.material_override = _make_hero_material(color, rim)
		_register_damage_visual_material(part.material_override)
		var material := part.material_override as ShaderMaterial
		if material != null:
			material.set_shader_parameter("rim_strength", glow)
			material.set_shader_parameter("texture_strength", 0.28)
	_build_skin_effects(int(skin.get("effect", 0)), energy, accent)

func _build_skin_effects(effect_tier: int, energy: Color, accent: Color) -> void:
	if skin_effect_root != null and is_instance_valid(skin_effect_root):
		skin_effect_root.queue_free()
	skin_effect_root = null
	skin_effect_spin = 0.0
	if effect_tier <= 0:
		return
	skin_effect_root = Node3D.new()
	skin_effect_root.name = "SkinSignatureEffects"
	visual_root.add_child(skin_effect_root)
	skin_effect_spin = 0.55 + float(effect_tier) * 0.22
	_add_skin_ring(1.02, 0.035, energy, Vector3(0.0, 1.35, 0.0), Vector3.ZERO)
	if effect_tier >= 2:
		_add_skin_ring(1.38, 0.025, accent, Vector3(0.0, 1.48, 0.0), Vector3(0.35, 0.0, 0.42))
		_add_skin_particles(energy, 36)
	if effect_tier >= 3:
		_add_skin_ring(0.68, 0.045, accent, Vector3(0.0, 2.75, 0.0), Vector3(0.0, 0.0, 0.0))
		for side in [-1.0, 1.0]:
			var shard := MeshInstance3D.new()
			var shard_mesh := PrismMesh.new()
			shard_mesh.size = Vector3(0.18, 1.15, 0.32)
			shard.mesh = shard_mesh
			shard.position = Vector3(side * 0.62, 1.55, 0.12)
			shard.rotation_degrees = Vector3(0.0, 0.0, side * -24.0)
			shard.material_override = _skin_emission_material(accent)
			skin_effect_root.add_child(shard)
		_add_skin_particles(accent, 56)

func _add_skin_ring(radius: float, thickness: float, color: Color, ring_position: Vector3, ring_rotation: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius
	torus.outer_radius = radius + thickness
	torus.rings = 32
	torus.ring_segments = 8
	ring.mesh = torus
	ring.position = ring_position
	ring.rotation = ring_rotation
	ring.material_override = _skin_emission_material(color)
	skin_effect_root.add_child(ring)

func _skin_emission_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.6
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = 0.82
	return material

func _add_skin_particles(color: Color, particle_count: int) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = particle_count
	particles.lifetime = 1.4
	particles.explosiveness = 0.0
	particles.emitting = true
	particles.position = Vector3(0.0, 1.35, 0.0)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.85
	process.direction = Vector3(0.0, 1.0, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = 0.12
	process.initial_velocity_max = 0.7
	process.gravity = Vector3(0.0, 0.18, 0.0)
	process.scale_min = 0.025
	process.scale_max = 0.075
	process.color = color
	particles.process_material = process
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.055
	particle_mesh.height = 0.11
	particles.draw_pass_1 = particle_mesh
	skin_effect_root.add_child(particles)


func create_skin_preview(viewport: SubViewport, skin_id: String) -> Node3D:
	for child in viewport.get_children():
		child.queue_free()
	viewport.own_world_3d = true
	var stage := Node3D.new()
	stage.name = "SkinPreviewStage"
	viewport.add_child(stage)
	var camera_preview := Camera3D.new()
	camera_preview.name = "SkinPreviewCamera"
	camera_preview.position = Vector3(0.0, 1.75, -5.8)
	camera_preview.fov = 38.0
	stage.add_child(camera_preview)
	camera_preview.look_at(Vector3(0.0, 1.35, 0.0), Vector3.UP)
	camera_preview.make_current()
	var preview_environment := Environment.new()
	preview_environment.background_mode = Environment.BG_COLOR
	preview_environment.background_color = Color(0.055, 0.075, 0.12)
	preview_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	preview_environment.ambient_light_color = Color(0.72, 0.78, 0.92)
	preview_environment.ambient_light_energy = 1.0
	var world_environment := WorldEnvironment.new()
	world_environment.environment = preview_environment
	stage.add_child(world_environment)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-32.0, -28.0, 0.0)
	key_light.light_energy = 1.8
	stage.add_child(key_light)
	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-2.2, 2.0, 2.0)
	fill_light.light_color = Color(0.35, 0.62, 1.0)
	fill_light.light_energy = 1.0
	fill_light.omni_range = 8.0
	stage.add_child(fill_light)
	var rim_light := OmniLight3D.new()
	rim_light.name = "PreviewRimLight"
	rim_light.position = Vector3(0.8, 2.65, 2.0)
	rim_light.light_color = Color(0.18, 0.72, 1.0)
	rim_light.light_energy = 1.35
	rim_light.omni_range = 6.5
	stage.add_child(rim_light)
	var pedestal := MeshInstance3D.new()
	pedestal.name = "PreviewPedestal"
	var pedestal_mesh := CylinderMesh.new()
	pedestal_mesh.top_radius = 1.05
	pedestal_mesh.bottom_radius = 1.16
	pedestal_mesh.height = 0.16
	pedestal_mesh.radial_segments = 48
	pedestal.mesh = pedestal_mesh
	pedestal.position.y = -0.09
	var pedestal_material := StandardMaterial3D.new()
	pedestal_material.albedo_color = Color(0.035, 0.075, 0.14)
	pedestal_material.metallic = 0.62
	pedestal_material.roughness = 0.34
	pedestal_material.emission_enabled = true
	pedestal_material.emission = Color(0.015, 0.12, 0.22)
	pedestal_material.emission_energy_multiplier = 0.7
	pedestal.material_override = pedestal_material
	stage.add_child(pedestal)
	var pedestal_ring := MeshInstance3D.new()
	pedestal_ring.name = "PreviewPedestalAccent"
	var pedestal_ring_mesh := TorusMesh.new()
	pedestal_ring_mesh.inner_radius = 0.99
	pedestal_ring_mesh.outer_radius = 1.045
	pedestal_ring_mesh.rings = 48
	pedestal_ring_mesh.ring_segments = 8
	pedestal_ring.mesh = pedestal_ring_mesh
	pedestal_ring.position.y = 0.005
	pedestal_ring.rotation_degrees.x = 90.0
	var pedestal_ring_material := StandardMaterial3D.new()
	pedestal_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pedestal_ring_material.albedo_color = Color(0.10, 0.72, 1.0, 0.9)
	pedestal_ring_material.emission_enabled = true
	pedestal_ring_material.emission = Color(0.08, 0.62, 1.0)
	pedestal_ring_material.emission_energy_multiplier = 1.5
	pedestal_ring.material_override = pedestal_ring_material
	stage.add_child(pedestal_ring)
	var preview_model := visual_root.duplicate(7) as Node3D
	preview_model.name = "PreviewHero"
	preview_model.position = Vector3.ZERO
	preview_model.rotation = Vector3.ZERO
	preview_model.scale = Vector3.ONE
	for child in preview_model.get_children():
		if child.name == "SkinSignatureEffects":
			child.free()
	stage.add_child(preview_model)
	var skin: Dictionary = skin_system.call("_find_skin", skin_id)
	if skin.is_empty():
		skin = skin_system.call("_find_skin", "founder")
	_apply_skin_to_preview(preview_model, skin)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	return preview_model

func _apply_skin_to_preview(preview_model: Node3D, skin: Dictionary) -> void:
	var primary: Color = skin.get("primary", Color(0.055, 0.16, 0.48))
	var secondary: Color = skin.get("secondary", Color(0.62, 0.045, 0.085))
	var energy: Color = skin.get("energy", Color(0.12, 0.82, 1.0))
	var accent: Color = skin.get("accent", Color(1.0, 0.62, 0.08))
	var glow: float = float(skin.get("glow", 0.2))
	for part in preview_model.find_children("*", "MeshInstance3D", true, false):
		if part.name.ends_with("Ink"):
			continue
		var color := primary
		if part.name.contains("Shoulder") or part.name.contains("Forearm") or part.name.contains("Glove") or part.name.contains("Boot") or part.name.contains("Belt"):
			color = secondary
		elif part.name.contains("Visor"):
			color = energy
		elif part.name.contains("Crest"):
			color = accent
		part.material_override = _make_hero_material(color, energy)
		var material := part.material_override as ShaderMaterial
		if material != null:
			material.set_shader_parameter("rim_strength", glow)
			material.set_shader_parameter("texture_strength", 0.28)
	_add_preview_effects(preview_model, int(skin.get("effect", 0)), energy, accent)

func _add_preview_effects(root: Node3D, effect_tier: int, energy: Color, accent: Color) -> void:
	if effect_tier <= 0:
		return
	var effects := Node3D.new()
	effects.name = "SkinSignatureEffects"
	root.add_child(effects)
	_add_preview_ring(effects, 1.02, 0.035, energy, Vector3(0.0, 1.35, 0.0), Vector3.ZERO)
	if effect_tier >= 2:
		_add_preview_ring(effects, 1.38, 0.025, accent, Vector3(0.0, 1.48, 0.0), Vector3(0.35, 0.0, 0.42))
		_add_preview_particles(effects, energy, 36)
	if effect_tier >= 3:
		_add_preview_ring(effects, 0.68, 0.045, accent, Vector3(0.0, 2.75, 0.0), Vector3.ZERO)
		for side in [-1.0, 1.0]:
			var shard := MeshInstance3D.new()
			var mesh := PrismMesh.new()
			mesh.size = Vector3(0.18, 1.15, 0.32)
			shard.mesh = mesh
			shard.position = Vector3(side * 0.62, 1.55, 0.12)
			shard.rotation_degrees.z = side * -24.0
			shard.material_override = _skin_emission_material(accent)
			effects.add_child(shard)
		_add_preview_particles(effects, accent, 56)

func _add_preview_ring(parent: Node3D, radius: float, thickness: float, color: Color, at: Vector3, tilt: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius
	mesh.outer_radius = radius + thickness
	mesh.rings = 32
	mesh.ring_segments = 8
	ring.mesh = mesh
	ring.position = at
	ring.rotation = tilt
	ring.material_override = _skin_emission_material(color)
	parent.add_child(ring)

func _add_preview_particles(parent: Node3D, color: Color, count: int) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = count
	particles.lifetime = 1.5
	particles.position = Vector3(0.0, 1.35, 0.0)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.82
	process.direction = Vector3.UP
	process.spread = 180.0
	process.initial_velocity_min = 0.12
	process.initial_velocity_max = 0.65
	process.gravity = Vector3(0.0, 0.16, 0.0)
	process.scale_min = 0.025
	process.scale_max = 0.07
	process.color = color
	particles.process_material = process
	var dot := SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	particles.draw_pass_1 = dot
	parent.add_child(particles)


func get_skin_system() -> Node:
	return skin_system

func get_flight_telemetry() -> Dictionary:
	return {
		"speed": Vector2(velocity.x, velocity.z).length(),
		"vertical_speed": velocity.y,
		"lift_force": flight_lift_force,
		"bank_angle": flight_bank_angle,
		"boosting": boost_active,
		"flying": flying,
		"camera_fov": camera.fov if camera != null else 0.0,
		"pose_pitch": visual_root.rotation.x if visual_root != null else 0.0,
		"pose_roll": visual_root.rotation.z if visual_root != null else 0.0,
		"pose_visible": visual_root != null and visual_root.is_visible_in_tree()
	}

func _controller_feedback(weak: float, strong: float, duration: float) -> void:
	var feedback := get_node_or_null("/root/ControllerFeedback")
	if feedback != null:
		feedback.call("pulse", weak, strong, duration)

func _punch() -> void:
	if combat != null:
		combat.light_attack()

func _power() -> void:
	if combat != null:
		combat.sweep_attack()

func _nearest_target(max_distance: float) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := max_distance
	for node in get_tree().get_nodes_in_group("training_targets"):
		if node is Node3D:
			var distance := global_position.distance_to(node.global_position)
			if distance < nearest_distance:
				nearest = node
				nearest_distance = distance
	return nearest

func take_damage(amount: float) -> void:
	health = clampf(health - amount, 0.0, 100.0)
	health_changed.emit(health)
	_trigger_damage_visual_flash()
	_controller_feedback(0.22, 0.78, 0.14)

func get_hud_status() -> String:
	var flight_label := "FLIGHT" if flying else "GROUND"
	var combat_text: String = combat.get_status_text() if combat != null else "COMBAT --"
	if flying:
		var speed := Vector2(velocity.x, velocity.z).length()
		var vertical_label := "CLIMB" if velocity.y > 0.8 else ("DIVE" if velocity.y < -0.8 else "LEVEL")
		var boost_label := "  BOOST" if boost_active else ""
		return "HEALTH %03d   FLIGHT\nSPD %02d m/s  %s  V %+03d%s\n%s" % [roundi(health), roundi(speed), vertical_label, roundi(velocity.y), boost_label, combat_text]
	return "HEALTH %03d   %s\n%s" % [roundi(health), flight_label, combat_text]
