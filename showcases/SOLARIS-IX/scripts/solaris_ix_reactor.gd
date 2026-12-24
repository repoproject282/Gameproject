extends Node3D

# SOLARIS-IX Stage 1: static procedural mechanical assembly.
# Motion, user controls, explode mode, UI and energy effects are later stages.

const TAU_VALUE := PI * 2.0
const GEAR_MODULE := 0.042
const CORE_CENTER := Vector3(0.0, 3.4, 0.0)
const GIMBAL_RADII: Array[float] = [1.85, 1.54, 1.23]
const COIL_ANGLES: Array[float] = [35.0, 90.0, 145.0, 215.0, 325.0]

var titanium: StandardMaterial3D
var copper: StandardMaterial3D
var gold: StandardMaterial3D
var ivory_ceramic: StandardMaterial3D
var slate_ceramic: StandardMaterial3D
var dark_steel: StandardMaterial3D
var glass_material: ShaderMaterial
var crystal_material: StandardMaterial3D
var core_material: StandardMaterial3D


func _ready() -> void:
	_create_materials()
	_build_pedestal_and_dial()
	_build_pylons_and_crown()
	_build_gimbals()
	_build_coil_pods()
	_build_rear_gear_trains()
	_build_rear_bridge()
	_build_domes_and_core()
	print("SOLARIS_IX_STAGE_1=READY|STATIC_MODEL=COMPLETE|IMPORTED_ASSETS=0")


func _create_materials() -> void:
	titanium = _make_metal(Color("#3b404c"), 0.40)
	copper = _make_metal(Color("#c57b60"), 0.27)
	gold = _make_metal(Color("#e0c38a"), 0.20)
	dark_steel = _make_metal(Color("#181c25"), 0.34)

	var grain_noise := FastNoiseLite.new()
	grain_noise.seed = 913
	grain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grain_noise.frequency = 0.035
	grain_noise.fractal_octaves = 3
	var grain_texture := NoiseTexture2D.new()
	grain_texture.width = 256
	grain_texture.height = 256
	grain_texture.seamless = true
	grain_texture.noise = grain_noise
	titanium.roughness_texture = grain_texture
	copper.roughness_texture = grain_texture

	ivory_ceramic = StandardMaterial3D.new()
	ivory_ceramic.albedo_color = Color("#e8dfcc")
	ivory_ceramic.metallic = 0.24
	ivory_ceramic.roughness = 0.31
	ivory_ceramic.clearcoat_enabled = true
	ivory_ceramic.clearcoat = 0.55
	ivory_ceramic.clearcoat_roughness = 0.18

	slate_ceramic = StandardMaterial3D.new()
	slate_ceramic.albedo_color = Color("#252b37")
	slate_ceramic.metallic = 0.42
	slate_ceramic.roughness = 0.34
	slate_ceramic.clearcoat_enabled = true
	slate_ceramic.clearcoat = 0.48
	slate_ceramic.clearcoat_roughness = 0.2

	var glass_shader := Shader.new()
	glass_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(0.42, 0.72, 0.94, 1.0);
uniform float base_alpha = 0.025;
uniform float fresnel_alpha = 0.22;
void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);
	ALBEDO = tint.rgb;
	METALLIC = 0.12;
	ROUGHNESS = 0.08;
	ALPHA = clamp(base_alpha + fresnel * fresnel_alpha, 0.0, 0.28);
}
"""
	glass_material = ShaderMaterial.new()
	glass_material.shader = glass_shader

	crystal_material = StandardMaterial3D.new()
	crystal_material.albedo_color = Color(0.20, 0.62, 0.88, 0.22)
	crystal_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crystal_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	crystal_material.metallic = 0.18
	crystal_material.roughness = 0.075
	crystal_material.clearcoat_enabled = true
	crystal_material.clearcoat = 1.0
	crystal_material.clearcoat_roughness = 0.05
	crystal_material.emission_enabled = true
	crystal_material.emission = Color(0.025, 0.16, 0.34)
	crystal_material.emission_energy_multiplier = 0.22

	core_material = StandardMaterial3D.new()
	core_material.albedo_color = Color("#ff6413")
	core_material.metallic = 0.18
	core_material.roughness = 0.24
	core_material.emission_enabled = true
	core_material.emission = Color(1.0, 0.25, 0.035)
	core_material.emission_energy_multiplier = 2.1


func _make_metal(color_value: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color_value
	material.metallic = 1.0
	material.roughness = roughness_value
	material.clearcoat_enabled = true
	material.clearcoat = 0.18
	material.clearcoat_roughness = 0.22
	return material


func _add_mesh(parent: Node3D, mesh_resource: Mesh, material: Material, position_value: Vector3 = Vector3.ZERO, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh_resource
	instance.material_override = material
	instance.position = position_value
	instance.rotation = rotation_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	return instance


func _cylinder_mesh(top_radius: float, bottom_radius: float, height_value: float, segments: int = 64) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top_radius
	cylinder.bottom_radius = bottom_radius
	cylinder.height = height_value
	cylinder.radial_segments = segments
	cylinder.rings = 2
	return cylinder


func _add_cylinder(parent: Node3D, top_radius: float, bottom_radius: float, height_value: float, segments: int, material: Material, position_value: Vector3, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _add_mesh(parent, _cylinder_mesh(top_radius, bottom_radius, height_value, segments), material, position_value, rotation_value)


func _add_box(parent: Node3D, size_value: Vector3, material: Material, position_value: Vector3, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size_value
	return _add_mesh(parent, box, material, position_value, rotation_value)


func _add_sphere(parent: Node3D, radius: float, material: Material, position_value: Vector3, radial_segments: int = 32, rings: int = 20) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = radial_segments
	sphere.rings = rings
	return _add_mesh(parent, sphere, material, position_value)


func _add_torus(parent: Node3D, radius: float, tube_radius: float, material: Material, position_value: Vector3, rotation_value: Vector3 = Vector3.ZERO, ring_segments: int = 128, radial_segments: int = 16) -> MeshInstance3D:
	var torus := TorusMesh.new()
	# Godot TorusMesh sits in local XZ; translate three.js major/tube radii
	# to Godot inner/outer radii rather than treating them as the same values.
	torus.inner_radius = maxf(0.001, radius - tube_radius)
	torus.outer_radius = radius + tube_radius
	torus.ring_segments = ring_segments
	torus.rings = radial_segments
	return _add_mesh(parent, torus, material, position_value, rotation_value)


func _add_multimesh(parent: Node3D, source_mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = source_mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	return instance


func _rod_between(parent: Node3D, start_point: Vector3, end_point: Vector3, radius: float, material: Material, radial_segments: int = 24) -> MeshInstance3D:
	var direction := end_point - start_point
	var length_value := direction.length()
	if length_value <= 0.0001:
		return null
	var rod := _add_mesh(parent, _cylinder_mesh(radius, radius, length_value, radial_segments), material, (start_point + end_point) * 0.5)
	rod.quaternion = Quaternion(Vector3.UP, direction.normalized())
	return rod


func _build_tube(parent: Node3D, control_points: Array[Vector3], radius: float, material: Material, sides: int = 14) -> MeshInstance3D:
	if control_points.size() < 2:
		return null
	var curve := Curve3D.new()
	for point in control_points:
		curve.add_point(point)
	curve.bake_interval = 0.075
	var path_points := curve.get_baked_points()
	if path_points.size() < 2:
		return null

	var ring_vertices: Array = []
	var ring_normals: Array = []
	for point_index in range(path_points.size()):
		var previous: Vector3 = path_points[maxi(0, point_index - 1)]
		var following: Vector3 = path_points[mini(path_points.size() - 1, point_index + 1)]
		var tangent := (following - previous).normalized()
		var side_axis := tangent.cross(Vector3.UP)
		if side_axis.length_squared() < 0.0001:
			side_axis = tangent.cross(Vector3.RIGHT)
		side_axis = side_axis.normalized()
		var up_axis := tangent.cross(side_axis).normalized()
		var vertices_for_ring: Array[Vector3] = []
		var normals_for_ring: Array[Vector3] = []
		for side_index in range(sides):
			var angle := TAU_VALUE * float(side_index) / float(sides)
			var normal := (side_axis * cos(angle) + up_axis * sin(angle)).normalized()
			vertices_for_ring.append(path_points[point_index] + normal * radius)
			normals_for_ring.append(normal)
		ring_vertices.append(vertices_for_ring)
		ring_normals.append(normals_for_ring)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for path_index in range(path_points.size() - 1):
		for side_index in range(sides):
			var next_side := (side_index + 1) % sides
			var a: Vector3 = ring_vertices[path_index][side_index]
			var b: Vector3 = ring_vertices[path_index][next_side]
			var c: Vector3 = ring_vertices[path_index + 1][next_side]
			var d: Vector3 = ring_vertices[path_index + 1][side_index]
			var na: Vector3 = ring_normals[path_index][side_index]
			var nb: Vector3 = ring_normals[path_index][next_side]
			var nc: Vector3 = ring_normals[path_index + 1][next_side]
			var nd: Vector3 = ring_normals[path_index + 1][side_index]
			surface.set_normal(na)
			surface.add_vertex(a)
			surface.set_normal(nc)
			surface.add_vertex(c)
			surface.set_normal(nd)
			surface.add_vertex(d)
			surface.set_normal(na)
			surface.add_vertex(a)
			surface.set_normal(nb)
			surface.add_vertex(b)
			surface.set_normal(nc)
			surface.add_vertex(c)
	var mesh_resource := surface.commit()
	return _add_mesh(parent, mesh_resource, material)


func _build_pedestal_and_dial() -> void:
	# Stepped octagonal foot, bead-blasted fluted drum, and raised collars.
	_add_cylinder(self, 3.0, 3.12, 0.20, 8, titanium, Vector3(0, 0.10, 0))
	_add_torus(self, 3.05, 0.035, copper, Vector3(0, 0.205, 0))
	_add_cylinder(self, 2.66, 2.74, 0.36, 192, titanium, Vector3(0, 0.38, 0))

	var flute_mesh := BoxMesh.new()
	flute_mesh.size = Vector3(0.046, 0.32, 0.10)
	var flute_transforms: Array[Transform3D] = []
	for index in range(64):
		var angle := TAU_VALUE * float(index) / 64.0
		var origin := Vector3(cos(angle) * 2.70, 0.38, sin(angle) * 2.70)
		flute_transforms.append(Transform3D(Basis(Vector3.UP, -angle), origin))
	_add_multimesh(self, flute_mesh, copper, flute_transforms)

	_add_cylinder(self, 2.52, 2.60, 0.24, 128, titanium, Vector3(0, 0.68, 0))
	_add_torus(self, 2.73, 0.035, copper, Vector3(0, 0.22, 0))
	_add_torus(self, 2.66, 0.028, gold, Vector3(0, 0.56, 0))
	_add_torus(self, 2.54, 0.038, copper, Vector3(0, 0.80, 0))
	_add_torus(self, 1.70, 0.016, gold, Vector3(0, 0.825, 0))
	_add_cylinder(self, 2.605, 2.605, 0.055, 160, slate_ceramic, Vector3(0, 0.815, 0))

	_add_studs(self, 64, 2.42, 0.86, gold)
	_add_studs(self, 260, 2.60, 0.60, copper)
	_add_studs(self, 8, 2.88, 0.22, gold)

	# Central stepped bearing stack.
	_add_cylinder(self, 0.58, 0.64, 0.12, 64, dark_steel, Vector3(0, 0.91, 0))
	_add_torus(self, 0.59, 0.045, gold, Vector3(0, 0.99, 0))
	_add_cylinder(self, 0.43, 0.49, 0.18, 64, copper, Vector3(0, 1.07, 0))
	_add_cylinder(self, 0.28, 0.34, 0.26, 64, gold, Vector3(0, 1.28, 0))
	_add_torus(self, 0.31, 0.027, ivory_ceramic, Vector3(0, 1.39, 0))
	_add_cylinder(self, 0.12, 0.18, 0.30, 32, titanium, Vector3(0, 1.52, 0))

	# Engraved-style guilloche rings and 180 fine divisions on the dial.
	_add_cylinder(self, 2.37, 2.37, 0.026, 192, gold, Vector3(0, 0.848, 0))
	for radius in [0.62, 0.92, 1.22, 1.56, 1.88, 2.18, 2.30]:
		_add_torus(self, radius, 0.006, copper, Vector3(0, 0.866, 0), Vector3.ZERO, 160, 8)

	var tick_mesh := BoxMesh.new()
	tick_mesh.size = Vector3(0.19, 0.012, 0.022)
	var tick_transforms: Array[Transform3D] = []
	for index in range(180):
		var angle := TAU_VALUE * float(index) / 180.0
		var length_value := 0.075
		if index % 10 == 0:
			length_value = 0.19
		elif index % 5 == 0:
			length_value = 0.13
		var origin := Vector3(cos(angle), 0, sin(angle)) * (2.23 - length_value * 0.5)
		origin.y = 0.869
		var basis := Basis(Vector3.UP, -angle).scaled(Vector3(length_value / 0.19, 1, 1))
		tick_transforms.append(Transform3D(basis, origin))
	_add_multimesh(self, tick_mesh, dark_steel, tick_transforms)

	for index in range(12):
		var angle := TAU_VALUE * float(index) / 12.0
		var numeral := Label3D.new()
		numeral.text = str(index * 5)
		numeral.font_size = 24
		numeral.pixel_size = 0.0014
		numeral.modulate = Color(0.18, 0.20, 0.25, 1)
		numeral.outline_size = 2
		numeral.outline_modulate = Color(0.91, 0.78, 0.55, 1)
		numeral.position = Vector3(cos(angle) * 1.99, 0.872, sin(angle) * 1.99)
		numeral.rotation = Vector3(-PI * 0.5, -angle, 0)
		add_child(numeral)

	_add_studs(self, 24, 2.47, 0.875, titanium)
	for index in range(8):
		var angle := TAU_VALUE * float(index) / 8.0
		var jewel_material: Material = gold if index % 2 == 0 else copper
		_add_sphere(self, 0.045, jewel_material, Vector3(cos(angle) * 1.62, 0.888, sin(angle) * 1.62), 16, 10)


func _add_studs(parent: Node3D, count: int, radius: float, height_value: float, material: Material) -> void:
	var stud_mesh := _cylinder_mesh(0.032, 0.043, 0.055, 6)
	var transforms: Array[Transform3D] = []
	for index in range(count):
		var angle := TAU_VALUE * float(index) / float(count)
		var origin := Vector3(cos(angle) * radius, height_value, sin(angle) * radius)
		transforms.append(Transform3D(Basis(Vector3.UP, -angle), origin))
	_add_multimesh(parent, stud_mesh, material, transforms)


func _build_pylons_and_crown() -> void:
	var left_points: Array[Vector3] = [
		Vector3(-2.3, 0.75, 0.0),
		Vector3(-2.8, 1.8, 0.2),
		Vector3(-2.65, 2.9, 0.05),
		Vector3(-2.35, 3.5, 0.0),
		Vector3(-2.2, 4.7, -0.1),
		Vector3(-1.3, 5.6, -0.2),
		Vector3(0.0, 5.85, -0.2)
	]
	var right_points: Array[Vector3] = [
		Vector3(2.3, 0.75, 0.0),
		Vector3(2.75, 1.7, -0.2),
		Vector3(2.6, 2.8, 0.0),
		Vector3(2.33, 3.4, 0.0),
		Vector3(2.45, 4.35, 0.0)
	]
	_build_pylon(left_points, -1.0)
	_build_pylon(right_points, 1.0)

	_add_torus(self, 0.24, 0.04, gold, Vector3(0, 5.85, -0.2), Vector3(PI * 0.5, 0, 0))
	_add_sphere(self, 0.17, gold, Vector3(0, 5.85, -0.2), 24, 16)
	_add_sphere(self, 0.105, slate_ceramic, Vector3(0, 5.85, -0.2), 16, 10)
	_add_cylinder(self, 0.07, 0.12, 0.42, 8, gold, Vector3(0, 6.22, -0.2))
	_add_torus(self, 0.13, 0.022, copper, Vector3(0, 6.10, -0.2), Vector3(PI * 0.5, 0, 0))
	_add_cylinder(self, 0.13, 0.18, 0.30, 12, copper, Vector3(2.45, 4.50, 0))
	_add_sphere(self, 0.09, gold, Vector3(2.45, 4.73, 0), 20, 12)


func _build_pylon(points: Array[Vector3], side_sign: float) -> void:
	_build_tube(self, points, 0.14, titanium, 18)
	var offset_positive: Array[Vector3] = []
	var offset_negative: Array[Vector3] = []
	for point in points:
		offset_positive.append(point + Vector3(0, 0, 0.17))
		offset_negative.append(point - Vector3(0, 0, 0.17))
	_build_tube(self, offset_positive, 0.027, copper, 10)
	_build_tube(self, offset_negative, 0.027, copper, 10)

	for point_index in [1, 2, points.size() - 2]:
		var tangent := (points[mini(points.size() - 1, point_index + 1)] - points[maxi(0, point_index - 1)]).normalized()
		var collar := _add_torus(self, 0.155, 0.028, gold, points[point_index])
		collar.quaternion = Quaternion(Vector3.UP, tangent)

	_add_cylinder(self, 0.27, 0.36, 0.30, 8, titanium, Vector3(side_sign * 2.3, 0.95, 0.0))
	_add_torus(self, 0.28, 0.035, gold, Vector3(side_sign * 2.3, 1.10, 0))
	_rod_between(self, Vector3(side_sign * 1.75, 0.85, 0.65), Vector3(side_sign * 2.62, 2.5, 0.12), 0.055, titanium)
	_rod_between(self, Vector3(side_sign * 1.75, 0.85, 0.65), Vector3(side_sign * 2.20, 1.70, 0.38), 0.085, copper)
	_rod_between(self, Vector3(side_sign * 2.55, 3.4, 0), Vector3(side_sign * 1.86, 3.4, 0), 0.10, gold)
	var trunnion := _add_torus(self, 0.20, 0.045, copper, Vector3(side_sign * 2.42, 3.4, 0), Vector3(0, 0, -PI * 0.5))
	var pylon_jewel_material: Material = slate_ceramic if side_sign < 0.0 else ivory_ceramic
	_add_sphere(self, 0.11, pylon_jewel_material, Vector3(side_sign * 2.62, 3.4, 0), 16, 10)
	_add_sphere(self, 0.055, pylon_jewel_material, Vector3(side_sign * 2.62, 3.4, 0.075), 16, 10)


func _build_gimbals() -> void:
	for ring_index in range(GIMBAL_RADII.size()):
		var radius := GIMBAL_RADII[ring_index]
		var accent_material: Material = copper if ring_index % 2 == 0 else gold
		var band_material: Material = ivory_ceramic if ring_index % 2 == 0 else slate_ceramic
		# Three.js torus lies in XY; Godot TorusMesh is in XZ, hence +90° X.
		_add_torus(self, radius, 0.065, titanium, CORE_CENTER, Vector3(PI * 0.5, 0, 0), 192, 24)
		_add_torus(self, radius, 0.014, accent_material, CORE_CENTER + Vector3(0, 0, 0.068), Vector3(PI * 0.5, 0, 0), 192, 12)
		_add_torus(self, radius, 0.014, accent_material, CORE_CENTER - Vector3(0, 0, 0.068), Vector3(PI * 0.5, 0, 0), 192, 12)
		_add_torus(self, radius + 0.073, 0.018, band_material, CORE_CENTER, Vector3(PI * 0.5, 0, 0), 192, 10)

		var tick_mesh := BoxMesh.new()
		tick_mesh.size = Vector3(0.105, 0.016, 0.022)
		var tick_transforms: Array[Transform3D] = []
		for index in range(48):
			var angle := TAU_VALUE * float(index) / 48.0
			var tick_radius := radius + (0.075 if index % 4 == 0 else 0.0)
			var origin := CORE_CENTER + Vector3(cos(angle) * tick_radius, sin(angle) * tick_radius, 0.09)
			tick_transforms.append(Transform3D(Basis(Vector3.BACK, angle), origin))
		_add_multimesh(self, tick_mesh, gold, tick_transforms)

		for sign_value in [-1.0, 1.0]:
			_rod_between(self, CORE_CENTER + Vector3(sign_value * radius, 0, 0), CORE_CENTER + Vector3(sign_value * (radius + 0.20), 0, 0), 0.075, gold)
			_rod_between(self, CORE_CENTER + Vector3(0, sign_value * radius, 0), CORE_CENTER + Vector3(0, sign_value * (radius + 0.17), 0), 0.060, titanium)
			_add_sphere(self, 0.075, accent_material, CORE_CENTER + Vector3(sign_value * (radius + 0.20), 0, 0), 18, 10)


func _build_coil_pods() -> void:
	for pod_index in range(COIL_ANGLES.size()):
		var angle := deg_to_rad(COIL_ANGLES[pod_index])
		var pod := Node3D.new()
		pod.position = Vector3(cos(angle) * 2.08, 0.80, sin(angle) * 2.08)
		pod.rotation.y = -angle
		add_child(pod)

		_add_cylinder(pod, 0.27, 0.30, 0.10, 32, titanium, Vector3(0, 0.05, 0))
		_add_torus(pod, 0.285, 0.025, copper, Vector3(0, 0.09, 0))
		_add_cylinder(pod, 0.13, 0.13, 0.62, 24, titanium, Vector3(0, 0.40, 0))

		for coil_index in range(9):
			var coil_height := 0.15 + float(coil_index) * 0.052
			_add_torus(pod, 0.17, 0.026, copper, Vector3(0, coil_height, 0), Vector3.ZERO, 96, 12)

		var fin_mesh := BoxMesh.new()
		fin_mesh.size = Vector3(0.10, 0.46, 0.018)
		var fin_transforms: Array[Transform3D] = []
		for fin_index in range(10):
			var fin_angle := TAU_VALUE * float(fin_index) / 10.0
			var fin_origin := Vector3(cos(fin_angle) * 0.25, 0.36, sin(fin_angle) * 0.25)
			fin_transforms.append(Transform3D(Basis(Vector3.UP, -fin_angle), fin_origin))
		_add_multimesh(pod, fin_mesh, copper, fin_transforms)

		_add_cylinder(pod, 0.19, 0.25, 0.09, 8, gold, Vector3(0, 0.66, 0))
		_add_torus(pod, 0.18, 0.018, ivory_ceramic, Vector3(0, 0.715, 0))
		var pod_jewel_material: Material = slate_ceramic if pod_index % 2 == 0 else ivory_ceramic
		_add_sphere(pod, 0.07, pod_jewel_material, Vector3(0, 0.76, 0), 16, 10)


func _build_rear_gear_trains() -> void:
	# Four meshing rear gears. Their pitch radii use module × teeth / 2.
	var rear := Node3D.new()
	rear.position = Vector3(0, 0, -2.25)
	add_child(rear)

	var first := Vector3(-0.35, 1.60, 0.0)
	var first_teeth := 32
	var second_teeth := 16
	var third_teeth := 24
	var fourth_teeth := 12
	var second := first + Vector3(cos(0.0), sin(0.0), 0.0) * (GEAR_MODULE * float(first_teeth + second_teeth) * 0.5)
	var third := second + Vector3(cos(0.9), sin(0.9), 0.0) * (GEAR_MODULE * float(second_teeth + third_teeth) * 0.5)
	var fourth := first + Vector3(cos(3.6), sin(3.6), 0.0) * (GEAR_MODULE * float(first_teeth + fourth_teeth) * 0.5)
	_build_gear(rear, first_teeth, first, copper)
	_build_gear(rear, second_teeth, second, gold)
	_build_gear(rear, third_teeth, third, copper)
	_build_gear(rear, fourth_teeth, fourth, gold)

	var idler_group := Node3D.new()
	idler_group.position = Vector3(0, 0, -0.16)
	rear.add_child(idler_group)
	_build_gear(idler_group, 20, Vector3(-0.35, 1.60, 0), gold)

	# Deck gear train is rotated to lie flat on the pedestal.
	var deck := Node3D.new()
	deck.position = Vector3(0, 0.91, 0)
	deck.rotation.x = -PI * 0.5
	add_child(deck)

	var deck_root := Vector3.ZERO
	var deck_a_teeth := 48
	var deck_b_teeth := 12
	var deck_c_teeth := 14
	var deck_b := deck_root + Vector3(cos(-PI * 0.5), sin(-PI * 0.5), 0) * (GEAR_MODULE * float(deck_a_teeth + deck_b_teeth) * 0.5)
	var deck_c := deck_root + Vector3(cos(PI * 0.95), sin(PI * 0.95), 0) * (GEAR_MODULE * float(deck_a_teeth + deck_c_teeth) * 0.5)
	_build_gear(deck, deck_a_teeth, deck_root, gold)
	_build_gear(deck, deck_b_teeth, deck_b, copper)
	_build_gear(deck, deck_c_teeth, deck_c, copper)


func _build_gear(parent: Node3D, tooth_count: int, center: Vector3, material: Material) -> void:
	var pitch_radius := GEAR_MODULE * float(tooth_count) * 0.5
	var gear_root := Node3D.new()
	gear_root.position = center
	parent.add_child(gear_root)

	# Disc, rim, hub, spokes and individual teeth are separate meshes.
	_add_cylinder(gear_root, pitch_radius * 0.78, pitch_radius * 0.78, 0.075, maxi(48, tooth_count * 3), dark_steel, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	_add_torus(gear_root, pitch_radius * 0.74, 0.035, material, Vector3(0, 0, 0.045), Vector3(PI * 0.5, 0, 0), maxi(64, tooth_count * 4), 12)
	_add_cylinder(gear_root, pitch_radius * 0.23, pitch_radius * 0.23, 0.14, 32, gold, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	_add_sphere(gear_root, pitch_radius * 0.105, copper, Vector3(0, 0, 0.085), 16, 10)

	var tooth_mesh := BoxMesh.new()
	tooth_mesh.size = Vector3(GEAR_MODULE * 1.80, GEAR_MODULE * 0.78, 0.10)
	var tooth_transforms: Array[Transform3D] = []
	for tooth_index in range(tooth_count):
		var angle := TAU_VALUE * float(tooth_index) / float(tooth_count)
		var origin := Vector3(cos(angle), sin(angle), 0) * (pitch_radius + GEAR_MODULE * 0.36)
		tooth_transforms.append(Transform3D(Basis(Vector3.BACK, angle), origin))
	_add_multimesh(gear_root, tooth_mesh, material, tooth_transforms)

	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(pitch_radius * 0.72, 0.065, 0.075)
	var spoke_transforms: Array[Transform3D] = []
	for spoke_index in range(5):
		var angle := TAU_VALUE * float(spoke_index) / 5.0
		var origin := Vector3(cos(angle), sin(angle), 0) * pitch_radius * 0.34
		spoke_transforms.append(Transform3D(Basis(Vector3.BACK, angle), origin))
	_add_multimesh(gear_root, spoke_mesh, material, spoke_transforms)
	_add_torus(gear_root, pitch_radius * 0.29, 0.012, ivory_ceramic, Vector3(0, 0, 0.079), Vector3(PI * 0.5, 0, 0), 64, 8)

	for index in range(6):
		var angle := TAU_VALUE * float(index) / 6.0
		_add_sphere(gear_root, 0.026, ivory_ceramic, Vector3(cos(angle) * pitch_radius * 0.18, sin(angle) * pitch_radius * 0.18, 0.11), 12, 8)


func _build_rear_bridge() -> void:
	var bridge_points: Array[Vector3] = [
		Vector3(-1.6, 0.80, -2.0),
		Vector3(-1.0, 2.60, -2.45),
		Vector3(0.3, 3.0, -2.45),
		Vector3(1.9, 0.80, -1.75)
	]
	_build_tube(self, bridge_points, 0.045, titanium, 12)
	var bridge_rail: Array[Vector3] = []
	for point in bridge_points:
		bridge_rail.append(point + Vector3(0, 0, -0.075))
	_build_tube(self, bridge_rail, 0.018, copper, 10)

	for point in [Vector3(-1.2, 0.75, -2.07), Vector3(-0.35, 1.60, -2.54), Vector3(0.65, 2.12, -2.54)]:
		_add_sphere(self, 0.075, gold, point, 18, 10)
	_add_sphere(self, 0.045, slate_ceramic, Vector3(-0.35, 1.60, -2.61), 16, 10)
	_rod_between(self, Vector3(-2.1, 0.9, -2.0), Vector3(-1.75, 2.8, -2.0), 0.025, gold)
	_rod_between(self, Vector3(1.8, 0.9, -1.9), Vector3(2.1, 2.9, -1.9), 0.025, copper)


func _build_domes_and_core() -> void:
	# Two clear Fresnel caps open toward the core, aligned along +/- Z.
	var upper := _add_mesh(self, _hemisphere_mesh(2.12, 64, 24, 0.72), glass_material, CORE_CENTER)
	upper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lower := _add_mesh(self, _hemisphere_mesh(2.12, 64, 24, 0.72), glass_material, CORE_CENTER)
	lower.rotation.y = PI
	lower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_torus(self, 2.12 * sin(0.72), 0.022, gold, CORE_CENTER + Vector3(0, 0, 2.12 * cos(0.72)), Vector3(PI * 0.5, 0, 0), 192, 12)
	_add_torus(self, 2.12 * sin(0.72), 0.022, gold, CORE_CENTER - Vector3(0, 0, 2.12 * cos(0.72)), Vector3(PI * 0.5, 0, 0), 192, 12)

	_add_sphere(self, 0.30, core_material, CORE_CENTER, 48, 32)
	_add_mesh(self, _icosahedron_mesh(0.52), crystal_material, CORE_CENTER)

	# Gold wire cage follows the exact icosahedron edges around the crystal.
	var ico := _icosahedron_data()
	var ico_vertices: Array[Vector3] = ico["vertices"]
	var ico_faces: PackedInt32Array = ico["faces"]
	var seen_edges: Dictionary = {}
	for face_index in range(0, ico_faces.size(), 3):
		for edge_index in range(3):
			var a_index: int = ico_faces[face_index + edge_index]
			var b_index: int = ico_faces[face_index + ((edge_index + 1) % 3)]
			var low_index := mini(a_index, b_index)
			var high_index := maxi(a_index, b_index)
			var edge_key := "%d:%d" % [low_index, high_index]
			if seen_edges.has(edge_key):
				continue
			seen_edges[edge_key] = true
			_rod_between(self, CORE_CENTER + ico_vertices[low_index] * 0.535, CORE_CENTER + ico_vertices[high_index] * 0.535, 0.009, gold, 12)
	for vertex in ico_vertices:
		_add_sphere(self, 0.028, gold, CORE_CENTER + vertex * 0.535, 12, 8)


func _hemisphere_mesh(radius: float, radial_segments: int, rings: int, theta_limit: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring_index in range(rings):
		var theta_a := theta_limit * float(ring_index) / float(rings)
		var theta_b := theta_limit * float(ring_index + 1) / float(rings)
		for radial_index in range(radial_segments):
			var phi_a := TAU_VALUE * float(radial_index) / float(radial_segments)
			var phi_b := TAU_VALUE * float(radial_index + 1) / float(radial_segments)
			var n00 := Vector3(sin(theta_a) * cos(phi_a), sin(theta_a) * sin(phi_a), cos(theta_a)).normalized()
			var n01 := Vector3(sin(theta_a) * cos(phi_b), sin(theta_a) * sin(phi_b), cos(theta_a)).normalized()
			var n10 := Vector3(sin(theta_b) * cos(phi_a), sin(theta_b) * sin(phi_a), cos(theta_b)).normalized()
			var n11 := Vector3(sin(theta_b) * cos(phi_b), sin(theta_b) * sin(phi_b), cos(theta_b)).normalized()
			_add_triangle(surface, n00 * radius, n10 * radius, n11 * radius, n00, n10, n11)
			_add_triangle(surface, n00 * radius, n11 * radius, n01 * radius, n00, n11, n01)
	return surface.commit()


func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal_a: Vector3, normal_b: Vector3, normal_c: Vector3) -> void:
	surface.set_normal(normal_a)
	surface.add_vertex(a)
	surface.set_normal(normal_b)
	surface.add_vertex(b)
	surface.set_normal(normal_c)
	surface.add_vertex(c)


func _icosahedron_data() -> Dictionary:
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var vertices: Array[Vector3] = [
		Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
		Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
		Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1)
	]
	for index in range(vertices.size()):
		vertices[index] = vertices[index].normalized()
	var faces := PackedInt32Array([
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1
	])
	return {"vertices": vertices, "faces": faces}


func _icosahedron_mesh(radius: float) -> ArrayMesh:
	var data := _icosahedron_data()
	var vertices: Array[Vector3] = data["vertices"]
	var faces: PackedInt32Array = data["faces"]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face_index in range(0, faces.size(), 3):
		var a := vertices[faces[face_index]] * radius
		var b := vertices[faces[face_index + 1]] * radius
		var c := vertices[faces[face_index + 2]] * radius
		var normal := (b - a).cross(c - a).normalized()
		_add_triangle(surface, a, b, c, normal, normal, normal)
	return surface.commit()
