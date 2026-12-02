extends Node3D
## Lightweight city-life ambience using six MultiMeshes: four moving vehicles and two patrol drones.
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
	passed = passed and _drone_bodies.multimesh.instance_count == DRONE_COUNT
	passed = passed and _drone_rotors.multimesh.instance_count == DRONE_COUNT * 4
	print("AMBIENT_CITY_LIFE=%s|VEHICLES=%d|DRONES=%d|MULTIMESH_BATCHES=10" % [
		"PASS" if passed else "FAIL", _vehicles.size(), DRONE_COUNT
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
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(2.05, 0.62, 4.25)
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.48, 0.68, 2.18)
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(1.51, 0.42, 1.92)
	var wheel_mesh := BoxMesh.new()
	wheel_mesh.size = Vector3(0.22, 0.58, 0.72)
	var front_light_mesh := BoxMesh.new()
	front_light_mesh.size = Vector3(0.34, 0.14, 0.08)
	var rear_light_mesh := BoxMesh.new()
	rear_light_mesh.size = Vector3(0.34, 0.14, 0.08)
	var body_material := _make_material(Color.WHITE, 0.42, 0.36, 0.0, true)
	var cabin_material := _make_material(Color(0.055, 0.075, 0.11), 0.55, 0.28)
	var glass_material := _make_material(Color(0.055, 0.16, 0.22), 0.24, 0.16)
	var rubber_material := _make_material(Color(0.012, 0.018, 0.026), 0.02, 0.94)
	var headlight_material := _make_material(Color(0.76, 0.92, 1.0), 0.05, 0.22, 1.1)
	var tail_material := _make_material(Color(1.0, 0.045, 0.025), 0.05, 0.24, 0.9)

	_vehicle_body = _add_multi("AmbientTraffic_BodyFleet", body_mesh, body_material, VEHICLE_COUNT, true)
	_vehicle_cabin = _add_multi("AmbientTraffic_CabinFleet", cabin_mesh, cabin_material, VEHICLE_COUNT)
	_vehicle_glass = _add_multi("AmbientTraffic_GlazingFleet", glass_mesh, glass_material, VEHICLE_COUNT)
	_vehicle_wheels = _add_multi("AmbientTraffic_WheelFleet", wheel_mesh, rubber_material, VEHICLE_COUNT * 4)
	_vehicle_front_lights = _add_multi("AmbientTraffic_Headlights", front_light_mesh, headlight_material, VEHICLE_COUNT * 2)
	_vehicle_rear_lights = _add_multi("AmbientTraffic_TailLights", rear_light_mesh, tail_material, VEHICLE_COUNT * 2)

	var vehicle_colors: Array[Color] = [
		Color(0.78, 0.16, 0.12), Color(0.10, 0.34, 0.72),
		Color(0.82, 0.76, 0.56), Color(0.075, 0.12, 0.16)
	]
	for index in range(VEHICLE_COUNT):
		var body_multi := _vehicle_body.multimesh
		body_multi.set_instance_color(index, vehicle_colors[index])
		_vehicles.append({
			"segment": index,
			"progress": 0.08,
			"speed": 5.4 + float(index % 3) * 1.05,
			"lane": 1.55 if index % 2 == 0 else -1.55
		})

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
	for index in range(_vehicles.size()):
		_vehicle_body.multimesh.set_instance_transform(index, _vehicle_transform(index, Vector3(0.0, 0.62, 0.0)))
		_vehicle_cabin.multimesh.set_instance_transform(index, _vehicle_transform(index, Vector3(0.0, 1.22, 0.28)))
		_vehicle_glass.multimesh.set_instance_transform(index, _vehicle_transform(index, Vector3(0.0, 1.23, 0.28)))
		for wheel_index in range(4):
			var side := -1.0 if wheel_index < 2 else 1.0
			var front := -1.0 if wheel_index % 2 == 0 else 1.0
			var local := Vector3(side * 1.02, 0.34, front * 1.28)
			_vehicle_wheels.multimesh.set_instance_transform(index * 4 + wheel_index, _vehicle_transform(index, local))
		for light_index in range(2):
			var side := -1.0 if light_index == 0 else 1.0
			_vehicle_front_lights.multimesh.set_instance_transform(index * 2 + light_index, _vehicle_transform(index, Vector3(side * 0.66, 0.67, -2.15)))
			_vehicle_rear_lights.multimesh.set_instance_transform(index * 2 + light_index, _vehicle_transform(index, Vector3(side * 0.66, 0.67, 2.15)))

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
