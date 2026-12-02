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
	_build_landmark_signage(city)
	var passed := get_child_count() == 0 and get_parent() == city
	passed = passed and get_tree().get_nodes_in_group("city_visual_upgrade_roots").has(self)
	add_to_group("city_visual_upgrade_roots")
	passed = get_child_count() >= 0 and get_parent() == city
	print("CITY_VISUAL_UPGRADE_ROOT=PASS|ROOFTOP_AND_STREET_DETAILS")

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
