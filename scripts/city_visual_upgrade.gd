extends Node3D
## Low-draw-call district detail pass: roof silhouettes, pedestrian-scale furniture and landmark signage.
## Visual-only meshes; the existing city collision and regional LRU remain authoritative.

func _ready() -> void:
	var city := get_parent() as Node3D
	if city == null:
		push_error("CityVisualUpgrade requires a Node3D district parent.")
		return
	_build_rooftop_silhouettes(city)
	_build_street_furniture(city)
	_build_street_life(city)
	_build_landmark_signage(city)
	add_to_group("city_visual_upgrade_roots")
	var antenna := city.get_node_or_null("District_RooftopAntenna_MultiMesh") as MultiMeshInstance3D
	var signals := city.get_node_or_null("District_RooftopSignal_MultiMesh") as MultiMeshInstance3D
	var bollards := city.get_node_or_null("District_PedestrianBollards_MultiMesh") as MultiMeshInstance3D
	var canopy := city.get_node_or_null("District_StreetCanopy_MultiMesh") as MultiMeshInstance3D
	var lamp_posts := city.get_node_or_null("District_StreetLampPosts_MultiMesh") as MultiMeshInstance3D
	var lamp_heads := city.get_node_or_null("District_StreetLampHeads_MultiMesh") as MultiMeshInstance3D
	var benches := city.get_node_or_null("District_StreetBenches_MultiMesh") as MultiMeshInstance3D
	var bench_backs := city.get_node_or_null("District_StreetBenchBacks_MultiMesh") as MultiMeshInstance3D
	var planters := city.get_node_or_null("District_StreetPlanters_MultiMesh") as MultiMeshInstance3D
	var planter_greenery := city.get_node_or_null("District_StreetPlanterGreenery_MultiMesh") as MultiMeshInstance3D
	var signs := get_tree().get_nodes_in_group("district_wayfinding_signs")
	var passed := antenna != null and signals != null and bollards != null and canopy != null
	passed = passed and lamp_posts != null and lamp_heads != null and benches != null and bench_backs != null
	passed = passed and planters != null and planter_greenery != null
	passed = passed and antenna.multimesh != null and antenna.multimesh.instance_count == 16
	passed = passed and signals.multimesh != null and signals.multimesh.instance_count == 16
	passed = passed and bollards.multimesh != null and bollards.multimesh.instance_count == 32
	passed = passed and canopy.multimesh != null and canopy.multimesh.instance_count == 8
	passed = passed and lamp_posts.multimesh != null and lamp_posts.multimesh.instance_count == 8
	passed = passed and lamp_heads.multimesh != null and lamp_heads.multimesh.instance_count == 8
	passed = passed and benches.multimesh != null and benches.multimesh.instance_count == 8
	passed = passed and bench_backs.multimesh != null and bench_backs.multimesh.instance_count == 8
	passed = passed and planters.multimesh != null and planters.multimesh.instance_count == 8
	passed = passed and planter_greenery.multimesh != null and planter_greenery.multimesh.instance_count == 8
	passed = passed and signs.size() == 5 and get_parent() == city
	print("CITY_VISUAL_UPGRADE_ROOT=%s|ANTENNAS=%d|BEACONS=%d|BOLLARDS=%d|CANOPIES=%d|LAMPS=%d|BENCHES=%d|PLANTERS=%d|WAYFINDING=%d" % [
		"PASS" if passed else "FAIL",
		antenna.multimesh.instance_count if antenna != null and antenna.multimesh != null else 0,
		signals.multimesh.instance_count if signals != null and signals.multimesh != null else 0,
		bollards.multimesh.instance_count if bollards != null and bollards.multimesh != null else 0,
		canopy.multimesh.instance_count if canopy != null and canopy.multimesh != null else 0,
		lamp_posts.multimesh.instance_count if lamp_posts != null and lamp_posts.multimesh != null else 0,
		benches.multimesh.instance_count if benches != null and benches.multimesh != null else 0,
		planters.multimesh.instance_count if planters != null and planters.multimesh != null else 0,
		signs.size()
	])
	if not passed:
		push_error("City visual upgrade failed its actual MultiMesh/signage inventory gate.")

func _make_material(color: Color, metallic: float, roughness: float, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material

func _add_multimesh(parent: Node3D, node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.add_to_group("comic_toon_surfaces")
	parent.add_child(instance)
	return instance

func _build_rooftop_silhouettes(city: Node3D) -> void:
	var mast_mesh := BoxMesh.new()
	mast_mesh.size = Vector3(0.11, 2.3, 0.11)
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.17
	beacon_mesh.height = 0.34
	var mast_material := _make_material(Color(0.035, 0.075, 0.13), 0.78, 0.34)
	var beacon_material := _make_material(Color(0.12, 0.78, 1.0), 0.25, 0.22, 1.1)
	var mast_transforms: Array[Transform3D] = []
	var beacon_transforms: Array[Transform3D] = []
	var index := 0
	for x in [-48.0, -24.0, 24.0, 48.0]:
		for z in [-48.0, -24.0, 24.0, 48.0]:
			var height := 22.0 + float((index * 7) % 5) * 6.0
			var offset := Vector3(x + (5.4 if index % 2 == 0 else -5.4), height + 1.25, z + (4.2 if index % 3 == 0 else -4.2))
			mast_transforms.append(Transform3D(Basis(), offset))
			beacon_transforms.append(Transform3D(Basis(), offset + Vector3(0.0, 1.25, 0.0)))
			index += 1
	_add_multimesh(city, "District_RooftopAntenna_MultiMesh", mast_mesh, mast_material, mast_transforms)
	_add_multimesh(city, "District_RooftopSignal_MultiMesh", beacon_mesh, beacon_material, beacon_transforms)

func _build_street_furniture(city: Node3D) -> void:
	# Tuned: merge repeated bollards and traffic-signal posts into MultiMeshes to hold draw-call cost down.
	var bollard_mesh := CylinderMesh.new()
	bollard_mesh.top_radius = 0.09
	bollard_mesh.bottom_radius = 0.14
	bollard_mesh.height = 0.78
	bollard_mesh.radial_segments = 8
	var bollard_material := _make_material(Color(0.075, 0.13, 0.19), 0.66, 0.38)
	var bollards: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for index in range(8):
			var position := Vector3(side * (7.4 + float(index % 4) * 1.0), 0.48, -8.8 + float(index) * 2.5)
			bollards.append(Transform3D(Basis(), position))
			bollards.append(Transform3D(Basis(), Vector3(-position.z, position.y, position.x)))
	_add_multimesh(city, "District_PedestrianBollards_MultiMesh", bollard_mesh, bollard_material, bollards)

	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 1.05
	canopy_mesh.height = 1.75
	canopy_mesh.radial_segments = 10
	canopy_mesh.rings = 6
	var canopy_material := _make_material(Color(0.08, 0.33, 0.24), 0.0, 0.92)
	var canopy_transforms: Array[Transform3D] = []
	for position in [
		Vector3(-58.0, 3.1, -16.0), Vector3(-30.0, 3.1, -16.0),
		Vector3(30.0, 3.1, -16.0), Vector3(58.0, 3.1, -16.0),
		Vector3(-58.0, 3.1, 16.0), Vector3(-30.0, 3.1, 16.0),
		Vector3(30.0, 3.1, 16.0), Vector3(58.0, 3.1, 16.0)
	]:
		canopy_transforms.append(Transform3D(Basis().scaled(Vector3(1.15, 0.88, 1.0)), position))
	_add_multimesh(city, "District_StreetCanopy_MultiMesh", canopy_mesh, canopy_material, canopy_transforms)

func _build_street_life(city: Node3D) -> void:
	# Pedestrian-scale props break up empty curbside planes without per-prop draw calls.
	var lamp_mesh := CylinderMesh.new()
	lamp_mesh.top_radius = 0.055
	lamp_mesh.bottom_radius = 0.095
	lamp_mesh.height = 6.2
	lamp_mesh.radial_segments = 8
	var lamp_material := _make_material(Color(0.055, 0.085, 0.12), 0.72, 0.34)
	var lamp_transforms: Array[Transform3D] = []
	var lamp_head_mesh := BoxMesh.new()
	lamp_head_mesh.size = Vector3(0.62, 0.18, 0.34)
	var lamp_head_material := _make_material(Color(1.0, 0.66, 0.34), 0.08, 0.26, 1.35)
	var lamp_head_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for z in [-36.0, -12.0, 12.0, 36.0]:
			var position := Vector3(side * 12.35, 3.1, z)
			lamp_transforms.append(Transform3D(Basis(), position))
			lamp_head_transforms.append(Transform3D(Basis(), position + Vector3(0.0, 3.08, 0.0)))
	_add_multimesh(city, "District_StreetLampPosts_MultiMesh", lamp_mesh, lamp_material, lamp_transforms)
	_add_multimesh(city, "District_StreetLampHeads_MultiMesh", lamp_head_mesh, lamp_head_material, lamp_head_transforms)

	var bench_seat_mesh := BoxMesh.new()
	bench_seat_mesh.size = Vector3(0.62, 0.16, 2.15)
	var bench_back_mesh := BoxMesh.new()
	bench_back_mesh.size = Vector3(0.14, 0.82, 2.15)
	var bench_material := _make_material(Color(0.19, 0.24, 0.29), 0.42, 0.58)
	var bench_seats: Array[Transform3D] = []
	var bench_backs: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for z in [-28.0, -8.0, 8.0, 28.0]:
			var position := Vector3(side * 14.25, 0.62, z)
			bench_seats.append(Transform3D(Basis(), position))
			bench_backs.append(Transform3D(Basis(), position + Vector3(-side * 0.25, 0.49, 0.0)))
	_add_multimesh(city, "District_StreetBenches_MultiMesh", bench_seat_mesh, bench_material, bench_seats)
	_add_multimesh(city, "District_StreetBenchBacks_MultiMesh", bench_back_mesh, bench_material, bench_backs)

	var planter_mesh := BoxMesh.new()
	planter_mesh.size = Vector3(1.25, 0.68, 1.25)
	var planter_material := _make_material(Color(0.22, 0.27, 0.30), 0.18, 0.82)
	var planter_transforms: Array[Transform3D] = []
	var greenery_mesh := SphereMesh.new()
	greenery_mesh.radius = 0.68
	greenery_mesh.height = 1.18
	greenery_mesh.radial_segments = 10
	greenery_mesh.rings = 6
	var greenery_material := _make_material(Color(0.07, 0.29, 0.16), 0.0, 0.94)
	var greenery_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for z in [-40.0, -18.0, 18.0, 40.0]:
			var position := Vector3(side * 14.2, 0.36, z)
			planter_transforms.append(Transform3D(Basis(), position))
			greenery_transforms.append(Transform3D(Basis().scaled(Vector3(1.0, 0.82, 1.0)), position + Vector3(0.0, 0.78, 0.0)))
	_add_multimesh(city, "District_StreetPlanters_MultiMesh", planter_mesh, planter_material, planter_transforms)
	_add_multimesh(city, "District_StreetPlanterGreenery_MultiMesh", greenery_mesh, greenery_material, greenery_transforms)

func _build_landmark_signage(city: Node3D) -> void:
	var signs: Array[Dictionary] = [
		{"text":"CIVIC SPIRE", "position":Vector3(-42.0, 9.5, -32.0), "color":Color(0.12, 0.76, 1.0)},
		{"text":"HELIX PLAZA", "position":Vector3(42.0, 8.0, -28.0), "color":Color(0.98, 0.55, 0.22)},
		{"text":"FOUNDRY ROW", "position":Vector3(-42.0, 8.0, 50.0), "color":Color(1.0, 0.34, 0.22)},
		{"text":"SKYLINE EXCHANGE", "position":Vector3(42.0, 10.0, 50.0), "color":Color(0.48, 0.94, 0.72)},
		{"text":"CENTRAL STATION", "position":Vector3(0.0, 8.0, -54.0), "color":Color(0.88, 0.76, 1.0)}
	]
	for entry in signs:
		var label := Label3D.new()
		label.name = "District_Wayfinding_" + str(entry["text"]).replace(" ", "_")
		label.text = str(entry["text"])
		label.font_size = 44
		label.pixel_size = 0.012
		label.outline_size = 9
		label.modulate = entry["color"]
		label.position = entry["position"]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.add_to_group("district_wayfinding_signs")
		city.add_child(label)
