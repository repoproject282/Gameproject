extends Node3D
## Shared, shaped vehicle meshes and rooftop patrol drones, rendered through batched MultiMeshes.
## No per-vehicle physics bodies, scene instantiation or allocations are used during the update loop.

const VEHICLE_COUNT := 4
const DRONE_COUNT := 2
const ROUTE: Array[Vector3] = [
	Vector3(-70.0, 0.0, -64.0),
	Vector3(70.0, 0.0, -64.0),
	Vector3(70.0, 0.0, -32.0),
	Vector3(-70.0, 0.0, -32.0)
]

var _elapsed := 0.0
var _vehicles: Array[Dictionary] = []
var _vehicle_body: MultiMeshInstance3D
var _vehicle_cabin: MultiMeshInstance3D
var _vehicle_glass: MultiMeshInstance3D
var _vehicle_wheels: MultiMeshInstance3D
var _vehicle_front_lights: MultiMeshInstance3D
var _vehicle_rear_lights: MultiMeshInstance3D
var _vehicle_rims: MultiMeshInstance3D
var _vehicle_bumpers: MultiMeshInstance3D
var _vehicle_mirrors: MultiMeshInstance3D
var _vehicle_mesh_triangle_total := 0
var _drone_bodies: MultiMeshInstance3D
var _drone_arms: MultiMeshInstance3D
var _drone_rotors: MultiMeshInstance3D
var _drone_lights: MultiMeshInstance3D

func _ready() -> void:
	add_to_group("ambient_city_life")
	_build_vehicle_fleet()
	_build_rooftop_patrol_drones()
	_update_vehicle_transforms()
	_update_drone_transforms()
	var passed := _vehicles.size() == VEHICLE_COUNT
	passed = passed and _vehicle_body.multimesh.instance_count == VEHICLE_COUNT
	passed = passed and _vehicle_wheels.multimesh.instance_count == VEHICLE_COUNT * 4
	passed = passed and _vehicle_rims.multimesh.instance_count == VEHICLE_COUNT * 4
	passed = passed and _vehicle_bumpers.multimesh.instance_count == VEHICLE_COUNT * 2
	passed = passed and _vehicle_mirrors.multimesh.instance_count == VEHICLE_COUNT * 2
	passed = passed and _vehicle_mesh_triangle_total >= 900
	passed = passed and _drone_bodies.multimesh.instance_count == DRONE_COUNT
	passed = passed and _drone_rotors.multimesh.instance_count == DRONE_COUNT * 4
	print("AMBIENT_CITY_LIFE=%s|VEHICLES=%d|DRONES=%d|MULTIMESH_BATCHES=13|VEHICLE_GEOMETRY_TRIANGLES=%d" % [
		"PASS" if passed else "FAIL", _vehicles.size(), DRONE_COUNT, _vehicle_mesh_triangle_total
	])
	if not passed:
		push_error("Ambient city-life MultiMesh inventory validation failed.")

func _make_material(color: Color, metallic: float, roughness: float, emission: float = 0.0, vertex_color: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.vertex_color_use_as_albedo = vertex_color
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material

func _add_multi(name: String, mesh: Mesh, material: Material, count: int, use_colors: bool = false) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.use_colors = use_colors
	multi.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.name = name
	node.multimesh = multi
	node.material_override = material
	add_child(node)
	return node

func _build_vehicle_fleet() -> void:
	# Tuned: shared lofted meshes keep the city populated without one draw call per vehicle.
	var body_mesh := _build_vehicle_loft(false)
	var cabin_mesh := _build_vehicle_loft(true)
	var glass_mesh := _build_vehicle_glazing()
	var tyre_mesh := TorusMesh.new()
	tyre_mesh.inner_radius = 0.225
	tyre_mesh.outer_radius = 0.365
	tyre_mesh.rings = 24
	tyre_mesh.ring_segments = 12
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.205
	rim_mesh.bottom_radius = 0.205
	rim_mesh.height = 0.085
	rim_mesh.radial_segments = 24
	var bumper_mesh := CylinderMesh.new()
	bumper_mesh.top_radius = 0.075
	bumper_mesh.bottom_radius = 0.075
	bumper_mesh.height = 1.55
	bumper_mesh.radial_segments = 18
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.14
	lamp_mesh.height = 0.22
	lamp_mesh.radial_segments = 18
	lamp_mesh.rings = 10
	var mirror_mesh := SphereMesh.new()
	mirror_mesh.radius = 0.105
	mirror_mesh.height = 0.18
	mirror_mesh.radial_segments = 14
	mirror_mesh.rings = 8
	var body_material := _make_material(Color.WHITE, 0.42, 0.31, 0.0, true)
	var cabin_material := _make_material(Color(0.028, 0.043, 0.060), 0.52, 0.30)
	var glass_material := _make_material(Color(0.035, 0.13, 0.19), 0.48, 0.13)
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rubber_material := _make_material(Color(0.012, 0.016, 0.021), 0.02, 0.92)
	var rim_material := _make_material(Color(0.42, 0.50, 0.57), 0.82, 0.25)
	var bumper_material := _make_material(Color(0.10, 0.13, 0.17), 0.72, 0.34)
	var headlight_material := _make_material(Color(0.78, 0.93, 1.0), 0.04, 0.18, 1.25)
	var tail_material := _make_material(Color(1.0, 0.035, 0.018), 0.04, 0.20, 1.0)
	var mirror_material := _make_material(Color(0.16, 0.23, 0.28), 0.72, 0.18)

	_vehicle_body = _add_multi("AmbientTraffic_BodyFleet", body_mesh, body_material, VEHICLE_COUNT, true)
	_vehicle_cabin = _add_multi("AmbientTraffic_CabinFleet", cabin_mesh, cabin_material, VEHICLE_COUNT)
	_vehicle_glass = _add_multi("AmbientTraffic_GlazingFleet", glass_mesh, glass_material, VEHICLE_COUNT)
	_vehicle_wheels = _add_multi("AmbientTraffic_TyreFleet", tyre_mesh, rubber_material, VEHICLE_COUNT * 4)
	_vehicle_rims = _add_multi("AmbientTraffic_AlloyFleet", rim_mesh, rim_material, VEHICLE_COUNT * 4)
	_vehicle_bumpers = _add_multi("AmbientTraffic_BumperFleet", bumper_mesh, bumper_material, VEHICLE_COUNT * 2)
	_vehicle_front_lights = _add_multi("AmbientTraffic_Headlights", lamp_mesh, headlight_material, VEHICLE_COUNT * 2)
	_vehicle_rear_lights = _add_multi("AmbientTraffic_TailLights", lamp_mesh, tail_material, VEHICLE_COUNT * 2)
	_vehicle_mirrors = _add_multi("AmbientTraffic_MirrorFleet", mirror_mesh, mirror_material, VEHICLE_COUNT * 2)
	_vehicle_mesh_triangle_total = _mesh_triangle_count(body_mesh) + _mesh_triangle_count(cabin_mesh) \
		+ _mesh_triangle_count(glass_mesh) + _mesh_triangle_count(tyre_mesh) \
		+ _mesh_triangle_count(rim_mesh) + _mesh_triangle_count(bumper_mesh) \
		+ _mesh_triangle_count(lamp_mesh) + _mesh_triangle_count(mirror_mesh)

	var vehicle_colors: Array[Color] = [
		Color(0.78, 0.16, 0.12), Color(0.10, 0.34, 0.72),
		Color(0.82, 0.76, 0.56), Color(0.075, 0.12, 0.16)
	]
	for index in range(VEHICLE_COUNT):
		_vehicle_body.multimesh.set_instance_color(index, vehicle_colors[index])
		_vehicles.append({
			"segment": index,
			"progress": 0.08,
			"speed": 5.4 + float(index % 3) * 1.05,
			"lane": 1.55 if index % 2 == 0 else -1.55
		})

func _build_vehicle_loft(is_cabin: bool) -> ArrayMesh:
	var z_positions: Array[float]
	var widths: Array[float]
	var roof_scales: Array[float]
	if is_cabin:
		z_positions = [-1.04, -0.92, -0.68, -0.36, 0.18, 0.55, 0.86, 1.04]
		widths = [0.48, 0.60, 0.68, 0.72, 0.72, 0.69, 0.61, 0.49]
		roof_scales = [0.58, 0.78, 0.94, 1.0, 1.0, 0.96, 0.82, 0.62]
	else:
		z_positions = [-2.18, -2.05, -1.72, -1.20, -0.55, 0.55, 1.20, 1.72, 2.05, 2.18]
		widths = [0.66, 0.79, 0.91, 0.98, 1.0, 1.0, 0.98, 0.91, 0.79, 0.66]
		roof_scales = [0.60, 0.78, 0.92, 1.0, 1.0, 1.0, 0.98, 0.90, 0.76, 0.58]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first_ring: Array[Vector3] = _vehicle_loft_ring(z_positions[0], widths[0], roof_scales[0], is_cabin)
	var previous_ring: Array[Vector3] = first_ring
	var last_ring: Array[Vector3] = first_ring
	for station in range(1, z_positions.size()):
		var next_ring: Array[Vector3] = _vehicle_loft_ring(z_positions[station], widths[station], roof_scales[station], is_cabin)
		for edge in range(previous_ring.size()):
			var next_edge: int = (edge + 1) % previous_ring.size()
			_append_vehicle_quad(tool, previous_ring[next_edge], next_ring[next_edge], next_ring[edge], previous_ring[edge])
		previous_ring = next_ring
		last_ring = next_ring
	var cap_y: float = 0.0 if is_cabin else -0.04
	var first_center := Vector3(0.0, cap_y, z_positions[0])
	var last_center := Vector3(0.0, cap_y, z_positions[z_positions.size() - 1])
	for edge in range(first_ring.size()):
		var next_edge: int = (edge + 1) % first_ring.size()
		# Keep end-cap winding facing outward at both tapered ends.
		_append_vehicle_triangle(tool, first_center, first_ring[next_edge], first_ring[edge])
		_append_vehicle_triangle(tool, last_center, last_ring[edge], last_ring[next_edge])
	tool.generate_normals()
	tool.index()
	var mesh := ArrayMesh.new()
	tool.commit(mesh)
	return mesh

func _vehicle_loft_ring(z: float, half_width: float, roof_scale: float, is_cabin: bool) -> Array[Vector3]:
	var profile: Array[Vector2] = [
		Vector2(-0.66, -1.0), Vector2(0.66, -1.0), Vector2(0.86, -0.72),
		Vector2(0.98, -0.18), Vector2(0.94, 0.48), Vector2(0.78, 0.86),
		Vector2(0.64, 1.0), Vector2(-0.64, 1.0), Vector2(-0.78, 0.86),
		Vector2(-0.94, 0.48), Vector2(-0.98, -0.18), Vector2(-0.86, -0.72)
	]
	var points: Array[Vector3] = []
	for coordinate in profile:
		var y := 0.0
		if is_cabin:
			if coordinate.y <= -0.9:
				y = -0.12
			elif coordinate.y < -0.5:
				y = -0.045
			elif coordinate.y < 0.0:
				y = 0.13
			elif coordinate.y < 0.65:
				y = 0.36 * roof_scale
			elif coordinate.y < 0.95:
				y = 0.53 * roof_scale
			else:
				y = 0.60 * roof_scale
		else:
			if coordinate.y <= -0.9:
				y = -0.28
			elif coordinate.y < -0.5:
				y = -0.22
			elif coordinate.y < 0.0:
				y = -0.07
			elif coordinate.y < 0.65:
				y = 0.10 * roof_scale
			elif coordinate.y < 0.95:
				y = 0.21 * roof_scale
			else:
				y = 0.24 * roof_scale
		points.append(Vector3(coordinate.x * half_width, y, z))
	return points

func _build_vehicle_glazing() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Front/rear windscreens follow the sloped cabin profile instead of using a solid dark cube.
	_append_vehicle_quad(tool, Vector3(-0.55, 0.10, -0.83), Vector3(0.55, 0.10, -0.83),
		Vector3(0.43, 0.47, -0.55), Vector3(-0.43, 0.47, -0.55))
	_append_vehicle_quad(tool, Vector3(0.53, 0.10, 0.82), Vector3(-0.53, 0.10, 0.82),
		Vector3(-0.43, 0.43, 0.57), Vector3(0.43, 0.43, 0.57))
	for side_index in range(2):
		var side: float = -1.0 if side_index == 0 else 1.0
		var lower_x: float = side * 0.635
		var upper_x := side * 0.565
		_append_vehicle_quad(tool, Vector3(lower_x, 0.12, -0.58), Vector3(lower_x, 0.12, -0.06),
			Vector3(upper_x, 0.43, -0.08), Vector3(upper_x, 0.43, -0.50))
		_append_vehicle_quad(tool, Vector3(lower_x, 0.12, 0.04), Vector3(lower_x, 0.12, 0.56),
			Vector3(upper_x, 0.42, 0.50), Vector3(upper_x, 0.42, 0.10))
	tool.generate_normals()
	tool.index()
	var mesh := ArrayMesh.new()
	tool.commit(mesh)
	return mesh

func _append_vehicle_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var vertices: Array[Vector3] = [a, b, c, a, c, d]
	var uvs: Array[Vector2] = [
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0),
		Vector2(0.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)
	]
	for index in range(vertices.size()):
		tool.set_uv(uvs[index])
		tool.add_vertex(vertices[index])

func _append_vehicle_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)

func _mesh_triangle_count(mesh: Mesh) -> int:
	var triangles := 0
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.size() > 0:
			triangles += int(indices.size() / 3)
		else:
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			triangles += int(vertices.size() / 3)
	return triangles

func _build_rooftop_patrol_drones() -> void:
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 0.40
	body_mesh.radial_segments = 10
	body_mesh.rings = 6
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(1.52, 0.10, 0.16)
	var rotor_mesh := CylinderMesh.new()
	rotor_mesh.top_radius = 0.22
	rotor_mesh.bottom_radius = 0.22
	rotor_mesh.height = 0.06
	rotor_mesh.radial_segments = 8
	var light_mesh := SphereMesh.new()
	light_mesh.radius = 0.11
	light_mesh.height = 0.22
	var body_material := _make_material(Color(0.025, 0.055, 0.09), 0.78, 0.28)
	var arm_material := _make_material(Color(0.12, 0.20, 0.30), 0.68, 0.38)
	var rotor_material := _make_material(Color(0.035, 0.045, 0.06), 0.58, 0.42)
	var light_material := _make_material(Color(0.12, 0.80, 1.0), 0.18, 0.22, 1.5)
	_drone_bodies = _add_multi("AmbientPatrol_DroneBodies", body_mesh, body_material, DRONE_COUNT)
	_drone_arms = _add_multi("AmbientPatrol_DroneArms", arm_mesh, arm_material, DRONE_COUNT * 2)
	_drone_rotors = _add_multi("AmbientPatrol_DroneRotors", rotor_mesh, rotor_material, DRONE_COUNT * 4)
	_drone_lights = _add_multi("AmbientPatrol_DroneLights", light_mesh, light_material, DRONE_COUNT * 2)

func _vehicle_transform(index: int, local_offset: Vector3) -> Transform3D:
	var vehicle: Dictionary = _vehicles[index]
	var segment := int(vehicle["segment"])
	var progress := float(vehicle["progress"])
	var start := ROUTE[segment]
	var finish := ROUTE[(segment + 1) % ROUTE.size()]
	var direction := (finish - start).normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var basis := Basis(Vector3.UP, yaw)
	var centre := start.lerp(finish, progress)
	var lateral := Vector3(direction.z, 0.0, -direction.x) * float(vehicle["lane"])
	var origin := centre + lateral + basis * local_offset
	return Transform3D(basis, origin)

func _update_vehicle_transforms() -> void:
	var axle_rotation := Basis(Vector3.FORWARD, PI * 0.5)
	for index in range(_vehicles.size()):
		_vehicle_body.multimesh.set_instance_transform(index, _vehicle_transform(index, Vector3(0.0, 0.62, 0.0)))
		_vehicle_cabin.multimesh.set_instance_transform(index, _vehicle_transform(index, Vector3(0.0, 0.94, 0.28)))
		_vehicle_glass.multimesh.set_instance_transform(index, _vehicle_transform(index, Vector3(0.0, 0.94, 0.28)))
		for wheel_index in range(4):
			var side := -1.0 if wheel_index < 2 else 1.0
			var front := -1.0 if wheel_index % 2 == 0 else 1.0
			var tyre_position := Vector3(side * 1.02, 0.35, front * 1.30)
			var tyre_transform := _vehicle_transform(index, tyre_position)
			tyre_transform.basis = tyre_transform.basis * axle_rotation
			_vehicle_wheels.multimesh.set_instance_transform(index * 4 + wheel_index, tyre_transform)
			var rim_position := tyre_position + Vector3(side * 0.105, 0.0, 0.0)
			var rim_transform := _vehicle_transform(index, rim_position)
			rim_transform.basis = rim_transform.basis * axle_rotation
			_vehicle_rims.multimesh.set_instance_transform(index * 4 + wheel_index, rim_transform)
		for detail_index in range(2):
			var side := -1.0 if detail_index == 0 else 1.0
			var lamp_scale := Vector3(1.25, 0.58, 0.48)
			var front_lamp := _vehicle_transform(index, Vector3(side * 0.65, 0.65, -2.10))
			front_lamp.basis = front_lamp.basis.scaled(lamp_scale)
			_vehicle_front_lights.multimesh.set_instance_transform(index * 2 + detail_index, front_lamp)
			var rear_lamp := _vehicle_transform(index, Vector3(side * 0.65, 0.64, 2.10))
			rear_lamp.basis = rear_lamp.basis.scaled(Vector3(1.35, 0.62, 0.44))
			_vehicle_rear_lights.multimesh.set_instance_transform(index * 2 + detail_index, rear_lamp)
			var mirror := _vehicle_transform(index, Vector3(side * 0.77, 1.24, -0.53))
			mirror.basis = mirror.basis.scaled(Vector3(0.82, 0.72, 1.05))
			_vehicle_mirrors.multimesh.set_instance_transform(index * 2 + detail_index, mirror)
		for bumper_index in range(2):
			var front := -1.0 if bumper_index == 0 else 1.0
			var bumper := _vehicle_transform(index, Vector3(0.0, 0.40, front * 2.12))
			bumper.basis = bumper.basis * axle_rotation
			_vehicle_bumpers.multimesh.set_instance_transform(index * 2 + bumper_index, bumper)

func _advance_vehicle_routes(delta: float) -> void:
	for index in range(_vehicles.size()):
		var vehicle: Dictionary = _vehicles[index]
		var segment := int(vehicle["segment"])
		var start := ROUTE[segment]
		var finish := ROUTE[(segment + 1) % ROUTE.size()]
		var segment_length := start.distance_to(finish)
		if segment_length <= 0.001:
			continue
		var progress := float(vehicle["progress"]) + float(vehicle["speed"]) * delta / segment_length
		while progress >= 1.0:
			progress -= 1.0
			segment = (segment + 1) % ROUTE.size()
			start = ROUTE[segment]
			finish = ROUTE[(segment + 1) % ROUTE.size()]
			segment_length = start.distance_to(finish)
			if segment_length <= 0.001:
				break
		vehicle["segment"] = segment
		vehicle["progress"] = progress
		_vehicles[index] = vehicle

func _update_drone_transforms() -> void:
	for index in range(DRONE_COUNT):
		var phase := _elapsed * 0.18 + float(index) * PI
		var centre := Vector3(cos(phase) * 31.0, 18.0 + sin(_elapsed * 1.6 + float(index)) * 1.4, sin(phase) * 31.0)
		var yaw := -phase * 0.35
		var basis := Basis(Vector3.UP, yaw)
		_drone_bodies.multimesh.set_instance_transform(index, Transform3D(basis, centre))
		_drone_arms.multimesh.set_instance_transform(index * 2, Transform3D(basis, centre + basis * Vector3.ZERO))
		_drone_arms.multimesh.set_instance_transform(index * 2 + 1, Transform3D(basis * Basis(Vector3.UP, PI * 0.5), centre))
		for rotor_index in range(4):
			var x := -0.72 if rotor_index < 2 else 0.72
			var z := -0.72 if rotor_index % 2 == 0 else 0.72
			_drone_rotors.multimesh.set_instance_transform(index * 4 + rotor_index, Transform3D(basis, centre + basis * Vector3(x, 0.10, z)))
		for light_index in range(2):
			var side := -0.31 if light_index == 0 else 0.31
			_drone_lights.multimesh.set_instance_transform(index * 2 + light_index, Transform3D(basis, centre + basis * Vector3(side, -0.22, -0.26)))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	_advance_vehicle_routes(delta)
	_update_vehicle_transforms()
	_update_drone_transforms()
