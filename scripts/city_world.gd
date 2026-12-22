extends Node3D
const EnvironmentArtDirection = preload("res://scripts/environment_art_direction.gd")
## Procedural first district, navigation, discoverable landmarks and repeatable incidents.
## Procedural district plus an enterable combat facility for the first mission loop.
const MissionEnemy = preload("res://scripts/training_target.gd")
# ModKit environmental props by Jaron K. Bragg; CC0 1.0.
# Source: https://github.com/JaronKBragg7337/asset-pack-ue-threejs-blender-unity
const MODKIT_CRATE_STACK: PackedScene = preload("res://assets/modkit/SM_Crate_Stack.glb")
const MODKIT_DEBRIS_SCATTER: PackedScene = preload("res://assets/modkit/SM_Debris_Scatter.glb")

const BUILDING_PALETTE: Array[Color] = [
	Color(0.26, 0.32, 0.42), Color(0.46, 0.28, 0.23),
	Color(0.23, 0.35, 0.38), Color(0.35, 0.29, 0.42),
	Color(0.50, 0.43, 0.32), Color(0.24, 0.34, 0.28)
]
const LANDMARKS: Array[Dictionary] = [
	{"id":"civic_spire","name":"Civic Spire","position":Vector3(-42, 0, -42), "kind":"DISTRICT LANDMARK"},
	{"id":"helix_plaza","name":"Helix Plaza","position":Vector3(42, 0, -42), "kind":"PUBLIC SQUARE"},
	{"id":"foundry_row","name":"Foundry Row","position":Vector3(-42, 0, 42), "kind":"INDUSTRIAL"},
	{"id":"skyline_exchange","name":"Skyline Exchange","position":Vector3(42, 0, 42), "kind":"TOWER"},
	{"id":"central_station","name":"Central Station","position":Vector3(0, 0, -64), "kind":"TRANSIT"}
]
const MISSION_ROTATION: Array[Dictionary] = [
	{"title":"CIVIC DISTRESS","brief":"Reach the emergency beacon and secure the scene.", "destination":Vector3(0, 0, -82), "reward":250},
	{"title":"ROOFTOP RESPONSE","brief":"Respond to the rooftop signal at Skyline Exchange.", "destination":Vector3(6, 0, -82), "reward":350},
	{"title":"INDUSTRIAL RESCUE","brief":"Reach the Foundry Row incident marker.", "destination":Vector3(-6, 0, -82), "reward":300}
]

var discovered: Dictionary = {}
var waypoint_name := ""
var waypoint_position := Vector3.ZERO
var scan_time := 0.0
var map_visible := false
var mission_index := 0
var active_mission: Dictionary = {}
var credits := 0
var completed_missions := 0
var mission_phase := "idle"
var mission_hostiles: Array[Node3D] = []
var _foreground_window_transforms: Array[Transform3D] = []
var _foreground_window_colors: Array[Color] = []
var map_layer: CanvasLayer
var map_label: Label

func _ready() -> void:
	add_to_group("city_world")
	EnvironmentArtDirection.ensure_sky(self)
	_build_roads()
	_build_distant_horizon()
	_build_street_lights()
	_build_pedestrian_details()
	_build_city_blocks()
	_build_generated_rooftop_props()
	_build_generated_streetlamp_props()
	_build_generated_response_beacons()
	_build_landmarks()
	_build_mission_building()
	_build_map_overlay()

func _process(delta: float) -> void:
	scan_time = maxf(0.0, scan_time - delta)
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	if hero == null:
		return
	if not active_mission.is_empty():
		var destination: Vector3 = active_mission["destination"]
		if mission_phase == "approach" and hero.global_position.distance_to(destination) <= 15.0:
			_spawn_mission_hostiles(destination)
		elif mission_phase == "clear" and _remaining_mission_hostiles() == 0 and hero.global_position.distance_to(destination) <= 5.0:
			_complete_mission()
	if map_visible:
		_refresh_map_text()

func _build_mission_building() -> void:
	var center := Vector3(0, 0, -82)
	var shell := _material(Color(0.055, 0.12, 0.20), false, "concrete")
	var trim := _material(Color(0.10, 0.62, 0.78), true, "metal")
	var floor_material := _material(Color(0.18, 0.25, 0.32), false, "concrete")
	_add_box("MissionFacility_Floor", Vector3(24, 0.35, 20), center + Vector3(0, -0.12, 0), floor_material, true)
	_add_box("MissionFacility_BackWall", Vector3(24, 8, 1), center + Vector3(0, 4, -10), shell, true)
	_add_box("MissionFacility_LeftWall", Vector3(1, 8, 20), center + Vector3(-12, 4, 0), shell, true)
	_add_box("MissionFacility_RightWall", Vector3(1, 8, 20), center + Vector3(12, 4, 0), shell, true)
	_add_box("MissionFacility_FrontLeft", Vector3(9, 8, 1), center + Vector3(-7.5, 4, 10), shell, true)
	_add_box("MissionFacility_FrontRight", Vector3(9, 8, 1), center + Vector3(7.5, 4, 10), shell, true)
	_add_box("MissionFacility_EntranceLintel", Vector3(6, 2, 1), center + Vector3(0, 7, 10), trim, true)
	for x in [-8.0, -4.0, 4.0, 8.0]:
		_add_box("MissionFacility_InteriorPillar", Vector3(0.55, 6.5, 0.55), center + Vector3(x, 3.25, -1), trim, false)
		_add_box("MissionFacility_ConsoleBank", Vector3(2.2, 1.4, 0.7), center + Vector3(x * 0.72, 0.85, -7.2), shell, false)
	_add_box("MissionFacility_CentralConsole", Vector3(2.4, 1.1, 1.0), center + Vector3(0, 0.7, -5.5), trim, false)
	var beacon := MeshInstance3D.new()
	beacon.name = "MissionFacility_ObjectiveBeacon"
	var orb := SphereMesh.new()
	orb.radius = 0.48
	orb.height = 0.96
	beacon.mesh = orb
	beacon.material_override = trim
	beacon.position = center + Vector3(0, 2.2, -5.5)
	add_child(beacon)
	var title := Label3D.new()
	title.text = "MERIDIAN RESPONSE FACILITY"
	title.position = center + Vector3(0, 8.5, 0)
	title.font_size = 48
	title.pixel_size = 0.012
	title.modulate = Color(0.45, 0.9, 1.0)
	title.outline_size = 12
	add_child(title)
	_add_modkit_prop(MODKIT_CRATE_STACK, "Facility_CrateStack_LeftRear", center + Vector3(-8.7, 0.0, -6.6), 1.0, Vector3(1.7, 1.8, 1.5))
	_add_modkit_prop(MODKIT_DEBRIS_SCATTER, "Facility_DebrisScatter_RightFront", center + Vector3(8.2, 0.0, 6.0), 1.0)

func _add_modkit_prop(asset: PackedScene, node_name: String, world_position: Vector3, uniform_scale: float, collision_size: Vector3 = Vector3.ZERO) -> void:
	var prop := asset.instantiate() as Node3D
	if prop == null:
		push_warning("Could not instantiate environment asset: " + node_name)
		return
	prop.name = node_name
	prop.position = world_position
	prop.scale = Vector3.ONE * uniform_scale
	add_child(prop)
	_mark_comic_surfaces(prop)
	if collision_size.length_squared() > 0.001:
		var body := StaticBody3D.new()
		body.name = node_name + "_Collision"
		body.position = world_position + Vector3(0.0, collision_size.y * 0.5, 0.0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = collision_size
		shape.shape = box
		body.add_child(shape)
		add_child(body)

func _mark_comic_surfaces(node: Node) -> void:
	if node is MeshInstance3D:
		node.add_to_group("comic_toon_surfaces")
	for child in node.get_children():
		_mark_comic_surfaces(child)

func _spawn_mission_hostiles(destination: Vector3) -> void:
	mission_phase = "clear"
	mission_hostiles.clear()
	var encounter: Array[Dictionary] = [
		{"type":"striker", "offset":Vector3(-3.2, 0, -1.5)},
		{"type":"bruiser", "offset":Vector3(3.2, 0, -1.5)},
		{"type":"aerial", "offset":Vector3(0, 2.5, -5.0)},
		{"type":"boss", "offset":Vector3(0, 0, -8.0)}
	]
	for entry in encounter:
		var enemy := MissionEnemy.new() as CharacterBody3D
		enemy.name = "FacilityHostile_" + str(entry["type"]).capitalize()
		enemy.configure_archetype(str(entry["type"]))
		enemy.defeated_removes_target = true
		enemy.position = destination + entry["offset"]
		add_child(enemy)
		mission_hostiles.append(enemy)
	print("MISSION_PHASE=clear_hostiles COUNT=%d" % mission_hostiles.size())

func _remaining_mission_hostiles() -> int:
	var remaining := 0
	for enemy in mission_hostiles:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			remaining += 1
	return remaining

func _build_roads() -> void:
	var ground_material := _material(Color(0.095, 0.11, 0.14), false, "asphalt")
	_add_box("Distant_City_Ground_Skirt", Vector3(2000.0, 0.6, 2000.0), Vector3(0.0, -0.30, 0.0), ground_material, false)
	var road_material := _material(Color(0.18, 0.20, 0.24), false, "asphalt")
	var generated_road := "res://assets/textures/generated/asphalt_road_albedo.png"
	if ResourceLoader.exists(generated_road):
		road_material.albedo_texture = load(generated_road)
	var marking_material := _material(Color(0.95, 0.78, 0.30), false, "paint")
	for offset in [-64.0, -32.0, 0.0, 32.0, 64.0]:
		_add_box("Road_EW_%s" % str(offset), Vector3(180, 0.08, 12), Vector3(0, 0.035, offset), road_material, false)
		if is_zero_approx(offset):
			# Split the central avenue into east/west carriageways around the recessed canal.
			_add_box("Road_NS_Canal_West_Carriageway", Vector3(4.0, 0.08, 180), Vector3(-4.4, 0.04, 0), road_material, false)
			_add_box("Road_NS_Canal_East_Carriageway", Vector3(4.0, 0.08, 180), Vector3(4.4, 0.04, 0), road_material, false)
			_add_box("LaneMark_NS_Canal_West", Vector3(0.12, 0.025, 180), Vector3(-4.8, 0.09, 0), marking_material, false)
			_add_box("LaneMark_NS_Canal_East", Vector3(0.12, 0.025, 180), Vector3(4.8, 0.09, 0), marking_material, false)
		else:
			_add_box("Road_NS_%s" % str(offset), Vector3(12, 0.08, 180), Vector3(offset, 0.04, 0), road_material, false)
			for lane in [-1.8, 1.8]:
				_add_box("LaneMark_NS", Vector3(0.12, 0.025, 180), Vector3(offset + lane, 0.09, 0), marking_material, false)
		for lane in [-1.8, 1.8]:
			_add_box("LaneMark_EW", Vector3(180, 0.025, 0.12), Vector3(0, 0.09, offset + lane), marking_material, false)
	_build_central_canal()
	_build_avenue_light_decals()
	var plaza_material := _material(Color(0.36, 0.39, 0.44), false, "pavers")
	var generated_plaza := "res://assets/textures/generated/city_plaza_albedo.png"
	if ResourceLoader.exists(generated_plaza):
		plaza_material.albedo_texture = load(generated_plaza)
	_add_box("Helix_Plaza_Paving", Vector3(22, 0.12, 22), Vector3(42, 0.12, -42), plaza_material, false)

func _build_central_canal() -> void:
	# Recessed center water with three bridge decks at existing cross streets.
	var bed_material := _material(Color(0.008, 0.026, 0.060), false, "metal")
	_add_box("Central_Canal_Recessed_Bed", Vector3(4.25, 0.14, 174.0), Vector3(0.0, 0.0, 0.0), bed_material, false)
	var canal_bed := get_node_or_null("Central_Canal_Recessed_Bed") as MeshInstance3D
	if canal_bed != null:
		canal_bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rim_mesh := BoxMesh.new()
	rim_mesh.size = Vector3.ONE
	var rim_multi := MultiMesh.new()
	rim_multi.transform_format = MultiMesh.TRANSFORM_3D
	rim_multi.mesh = rim_mesh
	rim_multi.instance_count = 2
	rim_multi.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(0.22, 0.20, 174.0)), Vector3(-1.94, 0.13, 0.0)))
	rim_multi.set_instance_transform(1, Transform3D(Basis.from_scale(Vector3(0.22, 0.20, 174.0)), Vector3(1.94, 0.13, 0.0)))
	var rim_batch := MultiMeshInstance3D.new()
	rim_batch.name = "Central_Canal_Retaining_Rim_Batch"
	rim_batch.multimesh = rim_multi
	rim_batch.material_override = _material(Color(0.028, 0.085, 0.135), false, "metal")
	rim_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim_batch)

	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2.ONE
	var water_multi := MultiMesh.new()
	water_multi.transform_format = MultiMesh.TRANSFORM_3D
	water_multi.use_colors = true
	water_multi.mesh = water_plane
	var water_segments: Array[Vector2] = [
		Vector2(-77.0, 20.0), Vector2(-32.0, 58.0),
		Vector2(32.0, 58.0), Vector2(77.0, 20.0)
	]
	water_multi.instance_count = water_segments.size()
	for segment_index in range(water_segments.size()):
		var segment := water_segments[segment_index]
		water_multi.set_instance_transform(
			segment_index,
			Transform3D(Basis.from_scale(Vector3(3.42, 1.0, segment.y)), Vector3(0.0, 0.075, segment.x))
		)
		water_multi.set_instance_color(segment_index, Color(0.92, 0.98, 1.0, 1.0))
	var water_material := ShaderMaterial.new()
	water_material.shader = preload("res://materials/canal_water.gdshader")
	water_material.set_shader_parameter("deep_water", Color(0.004, 0.034, 0.090, 1.0))
	water_material.set_shader_parameter("cyan_caustic", Color(0.094, 0.878, 1.0, 1.0))
	water_material.set_shader_parameter("caustic_strength", 1.65)
	water_material.set_shader_parameter("surface_roughness", 0.22)
	var water_batch := MultiMeshInstance3D.new()
	water_batch.name = "Central_Canal_Water_Batch"
	water_batch.multimesh = water_multi
	water_batch.material_override = water_material
	water_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_batch)

	var bridge_mesh := BoxMesh.new()
	bridge_mesh.size = Vector3.ONE
	var bridge_multi := MultiMesh.new()
	bridge_multi.transform_format = MultiMesh.TRANSFORM_3D
	bridge_multi.mesh = bridge_mesh
	var bridge_positions: Array[float] = [-64.0, 0.0, 64.0]
	bridge_multi.instance_count = bridge_positions.size()
	for bridge_index in range(bridge_positions.size()):
		var crossing_z: float = bridge_positions[bridge_index]
		bridge_multi.set_instance_transform(
			bridge_index,
			Transform3D(Basis.from_scale(Vector3(4.25, 0.18, 6.0)), Vector3(0.0, 0.14, crossing_z))
		)
	var bridge_batch := MultiMeshInstance3D.new()
	bridge_batch.name = "Central_Canal_Crossing_Bridge_Batch"
	bridge_batch.multimesh = bridge_multi
	bridge_batch.material_override = _material(Color(0.035, 0.085, 0.14), false, "metal")
	bridge_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bridge_batch)
	print("CITY_CANAL_WATER=PASS|MULTIMESH_SEGMENTS=%d|WIDTH_M=3.42|LENGTH_M=156|BRIDGE_DECKS=3" % water_segments.size())

func _build_avenue_light_decals() -> void:
	var decal_shader := preload("res://materials/avenue_glow_decals.gdshader")
	var edge_plane := PlaneMesh.new()
	edge_plane.size = Vector2.ONE
	var edge_multi := MultiMesh.new()
	edge_multi.transform_format = MultiMesh.TRANSFORM_3D
	edge_multi.use_colors = true
	edge_multi.mesh = edge_plane
	edge_multi.instance_count = 2
	edge_multi.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(0.085, 1.0, 172.0)), Vector3(-1.66, 0.080, 0.0)))
	edge_multi.set_instance_transform(1, Transform3D(Basis.from_scale(Vector3(0.085, 1.0, 172.0)), Vector3(1.66, 0.080, 0.0)))
	edge_multi.set_instance_color(0, Color.WHITE)
	edge_multi.set_instance_color(1, Color.WHITE)
	var edge_material := ShaderMaterial.new()
	edge_material.shader = decal_shader
	edge_material.set_shader_parameter("glow_color", Color(0.035, 0.66, 0.90, 0.24))
	edge_material.set_shader_parameter("glow_energy", 0.70)
	var edge_batch := MultiMeshInstance3D.new()
	edge_batch.name = "Central_Canal_Cyan_Edge_Glow_Batch"
	edge_batch.multimesh = edge_multi
	edge_batch.material_override = edge_material
	edge_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge_batch)

	var pool_plane := PlaneMesh.new()
	pool_plane.size = Vector2.ONE
	var pool_multi := MultiMesh.new()
	pool_multi.transform_format = MultiMesh.TRANSFORM_3D
	pool_multi.use_colors = true
	pool_multi.mesh = pool_plane
	pool_multi.instance_count = 8
	var pool_index := 0
	for side in [-1.0, 1.0]:
		for lamp_z in [-64.0, -32.0, 32.0, 64.0]:
			var pool_transform := Transform3D(Basis.from_scale(Vector3(4.2, 1.0, 8.0)), Vector3(side * 14.5, 0.084, lamp_z))
			pool_multi.set_instance_transform(pool_index, pool_transform)
			pool_multi.set_instance_color(pool_index, Color(1.0, 0.88, 0.68, 1.0))
			pool_index += 1
	var pool_material := ShaderMaterial.new()
	pool_material.shader = decal_shader
	pool_material.set_shader_parameter("glow_color", Color(1.0, 0.48, 0.18, 0.20))
	pool_material.set_shader_parameter("glow_energy", 0.62)
	var pool_batch := MultiMeshInstance3D.new()
	pool_batch.name = "Avenue_Amber_Lamp_Pool_Batch"
	pool_batch.multimesh = pool_multi
	pool_batch.material_override = pool_material
	pool_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool_batch)
	print("CITY_AVENUE_LIGHT_DECALS=PASS|CYAN_EDGE_INSTANCES=2|AMBER_POOL_INSTANCES=%d|LOCAL_SHADOWS=0" % pool_index)

func _create_window_shader_material(grid: Vector2, fill: float, emission: float, roughness: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://materials/distant_skyline_windows.gdshader")
	material.set_shader_parameter("window_grid", grid)
	material.set_shader_parameter("window_emission_energy", emission)
	material.set_shader_parameter("window_fill", fill)
	material.set_shader_parameter("glass_roughness", roughness)
	material.set_shader_parameter("vertical_variation", 0.16)
	return material

func _build_distant_horizon() -> void:
	# Three instanced tiers create stepped silhouettes while keeping draw-call count low.
	var meshes: Array[BoxMesh] = []
	for dimensions in [Vector3.ONE, Vector3(0.76, 1.0, 0.78), Vector3(0.52, 1.0, 0.56)]:
		var mesh := BoxMesh.new()
		mesh.size = dimensions
		meshes.append(mesh)
	var batches: Array[MultiMesh] = []
	for tier in range(3):
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = meshes[tier]
		multi.instance_count = 56
		batches.append(multi)
		var node := MultiMeshInstance3D.new()
		node.name = "Distant_City_Tier_%d" % tier
		node.multimesh = multi
		node.custom_aabb = AABB(Vector3(-650.0, 0.0, -650.0), Vector3(1300.0, 150.0, 1300.0))
		add_child(node)
	var facade := _create_window_shader_material(Vector2(6.0, 18.0), 0.48, 1.82, 0.30)
	for child in get_children():
		if child is MultiMeshInstance3D and child.name.begins_with("Distant_City_Tier_"):
			child.material_override = facade
	var instance_index := 0
	for side in range(4):
		for index in range(12):
			var along := lerpf(-560.0, 560.0, float(index) / 11.0)
			var height := 30.0 + float((index * 17 + side * 11) % 68)
			var width := 18.0 + float((index * 7 + side * 5) % 17)
			var depth := 18.0 + float((index * 13 + side * 3) % 19)
			var x := along if side < 2 else (-520.0 if side == 2 else 520.0)
			var z := (-520.0 if side == 0 else (520.0 if side == 1 else along))
			_set_skyline_tiers(batches, instance_index, Vector3(x, 0.0, z), Vector3(width, height, depth), side * 12 + index)
			instance_index += 1
	for end_sign in [-1.0, 1.0]:
		for index in range(4):
			var x := -36.0 + float(index) * 24.0
			var height := 82.0 + float((index * 13 + int(end_sign > 0.0) * 17) % 42)
			var width := 22.0 + float(index % 2) * 7.0
			var depth := 26.0 + float((index + 1) % 3) * 5.0
			_set_skyline_tiers(batches, instance_index, Vector3(x, 0.0, end_sign * 500.0), Vector3(width, height, depth), 48 + int(end_sign > 0.0) * 4 + index)
			instance_index += 1
	print("CITY_HORIZON_SKYLINE=PASS|MULTIMESH_INSTANCES=%d|STEPPED_TIERS=3|RING_RADIUS=520M|AVENUE_ENDCAPS=8" % instance_index)

func _set_skyline_tiers(batches: Array[MultiMesh], index: int, origin: Vector3, dimensions: Vector3, seed: int) -> void:
	var base_size := Vector3(dimensions.x, dimensions.y * 0.72, dimensions.z)
	var base := Transform3D(Basis.from_scale(base_size), origin + Vector3(0.0, dimensions.y * 0.36, 0.0))
	var mid_size := Vector3(dimensions.x * 0.76, dimensions.y * 0.22, dimensions.z * 0.78)
	var mid := Transform3D(Basis.from_scale(mid_size), origin + Vector3(0.0, dimensions.y * 0.80, 0.0))
	var crown_size := Vector3(dimensions.x * 0.52, dimensions.y * 0.13, dimensions.z * 0.56)
	var crown := Transform3D(Basis.from_scale(crown_size), origin + Vector3(0.0, dimensions.y * 0.975, 0.0))
	# Moderate instance tints preserve visible dark-glass colour variation in the window shader.
	var tint := Color(1.0, 0.70, 0.46) if seed % 5 == 0 else Color(0.62, 0.80, 1.0)
	tint *= 0.88 + float(seed % 7) * 0.035
	batches[0].set_instance_transform(index, base)
	batches[1].set_instance_transform(index, mid)
	batches[2].set_instance_transform(index, crown)
	for batch in batches:
		batch.set_instance_color(index, tint)

func _build_street_lights() -> void:
	var pole_material := _material(Color(0.075, 0.095, 0.13), false, "metal")
	var lamp_material := _material(Color(1.0, 0.62, 0.34), true, "glass")
	lamp_material.emission = Color(1.0, 0.56, 0.25)
	lamp_material.emission_energy_multiplier = 1.25
	var positions: Array[Vector3] = [
		Vector3(-18.0, 0.0, -64.0), Vector3(18.0, 0.0, -64.0),
		Vector3(-18.0, 0.0, -32.0), Vector3(18.0, 0.0, -32.0),
		Vector3(-18.0, 0.0, 32.0), Vector3(18.0, 0.0, 32.0),
		Vector3(-18.0, 0.0, 64.0), Vector3(18.0, 0.0, 64.0)
	]
	for index in range(positions.size()):
		var base: Vector3 = positions[index]
		var pole := MeshInstance3D.new()
		pole.name = "StreetLamp_Pole_%02d" % index
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.12
		pole_mesh.bottom_radius = 0.18
		pole_mesh.height = 5.8
		pole.mesh = pole_mesh
		pole.material_override = pole_material
		pole.position = base + Vector3(0.0, 2.9, 0.0)
		add_child(pole)
		var arm := MeshInstance3D.new()
		arm.name = "StreetLamp_Arm_%02d" % index
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(1.7, 0.12, 0.12)
		arm.mesh = arm_mesh
		arm.material_override = pole_material
		arm.position = base + Vector3(0.72, 5.55, 0.0)
		add_child(arm)
		var fixture := MeshInstance3D.new()
		fixture.name = "StreetLamp_Fixture_%02d" % index
		var fixture_mesh := SphereMesh.new()
		fixture_mesh.radius = 0.22
		fixture_mesh.height = 0.44
		fixture.mesh = fixture_mesh
		fixture.material_override = lamp_material
		fixture.position = base + Vector3(1.48, 5.48, 0.0)
		add_child(fixture)



func _build_generated_rooftop_props() -> void:
	var placements: Array[Transform3D] = []
	var building_positions := [
		Vector3(-48.0, 22.0, -48.0), Vector3(-24.0, 28.0, -24.0),
		Vector3(24.0, 34.0, 24.0), Vector3(48.0, 40.0, 48.0),
		Vector3(-48.0, 46.0, 48.0), Vector3(24.0, 22.0, -48.0),
		Vector3(-24.0, 34.0, 24.0), Vector3(48.0, 28.0, -24.0)
	]
	for index in range(building_positions.size()):
		var origin: Vector3 = building_positions[index]
		origin.y += 2.5
		placements.append(Transform3D(Basis(Vector3.UP, float(index % 4) * PI * 0.5), origin))
	_add_generated_prop_multimesh("res://assets/props/generated/rooftop_ac_unit.glb", "Generated_Rooftop_AC_Units", placements)
	print("CITY_PROP_GROUNDING=ROOFTOP_AC|COUNT=%d|ROOF_TOP_OFFSETS=2.5M" % placements.size())

func _build_generated_streetlamp_props() -> void:
	var placements: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for step in range(6):
			var z := -60.0 + float(step) * 24.0
			var origin := Vector3(side * 18.0, 0.0, z)
			var rotation := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
			placements.append(Transform3D(rotation, origin))
	_add_generated_prop_multimesh("res://assets/props/generated/streetlamp_modern.glb", "Generated_Avenue_Streetlamps", placements)
	print("CITY_PROP_GROUNDING=AVENUE_STREETLAMPS|COUNT=%d|GROUND_Y=0.0M" % placements.size())

func _build_generated_response_beacons() -> void:
	var placements: Array[Transform3D] = []
	for index in range(LANDMARKS.size()):
		var origin: Vector3 = LANDMARKS[index]["position"] + Vector3(0.0, 0.15, 0.0)
		placements.append(Transform3D(Basis(Vector3.UP, float(index) * PI * 0.4), origin))
	_add_generated_prop_multimesh("res://assets/props/generated/response_beacon.glb", "Generated_District_Response_Beacons", placements)
	print("CITY_PROP_GROUNDING=RESPONSE_BEACONS|COUNT=%d|GROUND_OFFSET=0.15M" % placements.size())

func _add_generated_prop_multimesh(resource_path: String, batch_name: String, placements: Array[Transform3D]) -> void:
	if not ResourceLoader.exists(resource_path) or placements.is_empty():
		return
	var packed := load(resource_path) as PackedScene
	if packed == null:
		push_warning("Generated city prop is not a PackedScene: " + resource_path)
		return
	var instance := packed.instantiate()
	if instance == null:
		push_warning("Could not instantiate generated city prop: " + resource_path)
		return
	var mesh := _find_first_prop_mesh(instance)
	instance.free()
	if mesh == null:
		push_warning("Generated city prop contains no MeshInstance3D mesh: " + resource_path)
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = placements.size()
	for index in range(placements.size()):
		multimesh.set_instance_transform(index, placements[index])
	var batch := MultiMeshInstance3D.new()
	batch.name = batch_name
	batch.multimesh = multimesh
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(batch)
	print("CITY_PROP_MULTIMESH=PASS|NAME=%s|INSTANCES=%d" % [batch_name, placements.size()])

func _find_first_prop_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh != null:
		return node.mesh
	for child in node.get_children():
		var found := _find_first_prop_mesh(child)
		if found != null:
			return found
	return null

func _build_pedestrian_details() -> void:
	# Small shared-material street furniture and low-poly planting give sidewalks
	# readable scale while keeping the city scene light for mobile rendering.
	var planter_material := _material(Color(0.10, 0.17, 0.22), false, "concrete")
	var trunk_material := _material(Color(0.24, 0.15, 0.09), false, "wood")
	var leaf_material := _material(Color(0.12, 0.42, 0.30), false, "foliage")
	var bench_material := _material(Color(0.28, 0.20, 0.12), false, "wood")
	for index in range(6):
		var x := -54.0 + float(index) * 21.6
		var z := -14.0 if index % 2 == 0 else 14.0
		_add_box("SidewalkPlanter_%02d" % index, Vector3(2.4, 0.65, 2.4), Vector3(x, 0.34, z), planter_material, true)
		var trunk := MeshInstance3D.new()
		trunk.name = "StreetTree_Trunk_%02d" % index
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.18
		trunk_mesh.bottom_radius = 0.24
		trunk_mesh.height = 2.2
		trunk.mesh = trunk_mesh
		trunk.material_override = trunk_material
		trunk.position = Vector3(x, 1.75, z)
		trunk.add_to_group("comic_toon_surfaces")
		add_child(trunk)
		var crown := MeshInstance3D.new()
		crown.name = "StreetTree_Crown_%02d" % index
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 1.05
		crown_mesh.height = 1.8
		crown.mesh = crown_mesh
		crown.material_override = leaf_material
		crown.position = Vector3(x, 3.0, z)
		crown.add_to_group("comic_toon_surfaces")
		add_child(crown)
		if index % 2 == 0:
			_add_box("SidewalkBench_%02d_Seat" % index, Vector3(2.0, 0.12, 0.55), Vector3(x + 3.2, 0.65, z), bench_material, false)
			for leg in [-0.75, 0.75]:
				_add_box("SidewalkBench_%02d_Leg" % index, Vector3(0.12, 0.62, 0.12), Vector3(x + 3.2 + leg, 0.34, z), trunk_material, false)
	# Compact public-realm props break up the repeated sidewalk silhouettes.
	for prop_index in range(3):
		var prop_x := -42.0 + float(prop_index) * 42.0
		var prop_z := -14.0 if prop_index % 2 == 0 else 14.0
		var bin_material := _material(Color(0.075, 0.11, 0.15), false, "metal")
		var bin := MeshInstance3D.new()
		bin.name = "SidewalkBin_%02d" % prop_index
		var bin_mesh := CylinderMesh.new()
		bin_mesh.top_radius = 0.25
		bin_mesh.bottom_radius = 0.30
		bin_mesh.height = 0.72
		bin.mesh = bin_mesh
		bin.material_override = bin_material
		bin.position = Vector3(prop_x + 5.0, 0.48, prop_z)
		bin.add_to_group("comic_toon_surfaces")
		add_child(bin)
		_add_box("SidewalkBin_Lid_%02d" % prop_index, Vector3(0.62, 0.08, 0.62), Vector3(prop_x + 5.0, 0.86, prop_z), bin_material, false)
		var rack_material := _material(Color(0.16, 0.22, 0.29), false, "metal")
		for rack_side in [-0.55, 0.55]:
			var rack_post := MeshInstance3D.new()
			rack_post.name = "BikeRackPost_%02d_%s" % [prop_index, str(rack_side)]
			var rack_mesh := CylinderMesh.new()
			rack_mesh.top_radius = 0.045
			rack_mesh.bottom_radius = 0.045
			rack_mesh.height = 0.68
			rack_post.mesh = rack_mesh
			rack_post.material_override = rack_material
			rack_post.position = Vector3(prop_x - 2.8 + rack_side, 0.34, prop_z)
			add_child(rack_post)
		_add_box("BikeRackRail_%02d" % prop_index, Vector3(1.18, 0.08, 0.08), Vector3(prop_x - 2.8, 0.68, prop_z), rack_material, false)
	# Clearly readable zebra crossings frame the main intersection without collision overhead.
	var crosswalk_material := _material(Color(0.86, 0.90, 0.96), false, "paint")
	for stripe in range(7):
		var offset := -4.2 + float(stripe) * 1.4
		_add_box("Crosswalk_North_%02d" % stripe, Vector3(0.82, 0.035, 1.1), Vector3(offset, 0.12, -5.65), crosswalk_material, false)
		_add_box("Crosswalk_South_%02d" % stripe, Vector3(0.82, 0.035, 1.1), Vector3(offset, 0.12, 5.65), crosswalk_material, false)
		_add_box("Crosswalk_West_%02d" % stripe, Vector3(1.1, 0.035, 0.82), Vector3(-5.65, 0.12, offset), crosswalk_material, false)
		_add_box("Crosswalk_East_%02d" % stripe, Vector3(1.1, 0.035, 0.82), Vector3(5.65, 0.12, offset), crosswalk_material, false)

func _build_city_blocks() -> void:
	_foreground_window_transforms.clear()
	_foreground_window_colors.clear()
	# One shared prop/material set, with more architectural variety in the skyline.
	var rooftop_shell := _material(Color(0.075, 0.105, 0.16), false, "metal")
	var rooftop_vent := _material(Color(0.28, 0.34, 0.42), false, "metal")
	var rooftop_beacon := _material(Color(0.12, 0.82, 1.0), true, "glass")
	var index := 0
	for x in [-48.0, -24.0, 24.0, 48.0]:
		for z in [-48.0, -24.0, 24.0, 48.0]:
			var height := 22.0 + float((index * 7) % 5) * 6.0
			var width := 12.0 + float(index % 3) * 1.8
			var depth := 11.0 + float((index + 1) % 3) * 1.7
			var base := BUILDING_PALETTE[index % BUILDING_PALETTE.size()]
			var shell_material := _material(base, false, "brick" if index % 4 == 1 else "concrete")
			_add_city_tower(index, x, z, width, height, depth, shell_material)
			_add_window_bands(x, z, width, depth, height, index)
			_add_building_facade_details(x, z, width, depth, height, index)
			_add_rooftop_equipment(x, z, width, depth, height, index, rooftop_shell, rooftop_vent, rooftop_beacon)
			index += 1
	_build_foreground_window_batch()

func _build_foreground_window_batch() -> void:
	if _foreground_window_transforms.is_empty():
		return
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3.ONE
	var window_multi := MultiMesh.new()
	window_multi.transform_format = MultiMesh.TRANSFORM_3D
	window_multi.use_colors = true
	window_multi.mesh = window_mesh
	window_multi.instance_count = _foreground_window_transforms.size()
	for pane_index in range(_foreground_window_transforms.size()):
		window_multi.set_instance_transform(pane_index, _foreground_window_transforms[pane_index])
		window_multi.set_instance_color(pane_index, _foreground_window_colors[pane_index])
	var window_batch := MultiMeshInstance3D.new()
	window_batch.name = "Foreground_Facade_Window_Batch"
	window_batch.multimesh = window_multi
	window_batch.material_override = _create_window_shader_material(Vector2(5.0, 1.0), 0.52, 1.85, 0.27)
	window_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(window_batch)
	print("CITY_FOREGROUND_WINDOW_BATCH=PASS|INSTANCES=%d|MULTIMESH=YES" % _foreground_window_transforms.size())

func _add_city_tower(seed: int, x: float, z: float, width: float, height: float, depth: float, shell_material: StandardMaterial3D) -> void:
	var podium := MeshInstance3D.new()
	podium.name = "District_Tower_Podium_%02d" % seed
	var podium_mesh := BoxMesh.new()
	podium_mesh.size = Vector3(width * 1.08, 2.2, depth * 1.08)
	podium.mesh = podium_mesh
	podium.scale = Vector3.ONE
	podium.position = Vector3(x, 1.1, z)
	podium.material_override = shell_material
	podium.add_to_group("comic_toon_surfaces")
	add_child(podium)

	var tower := MeshInstance3D.new()
	tower.name = "District_TaperedTower_%02d" % seed
	var tower_mesh := BoxMesh.new()
	tower_mesh.size = Vector3(width, height - 2.2, depth)
	tower.mesh = tower_mesh
	tower.scale = Vector3.ONE
	tower.position = Vector3(x, (height - 2.2) * 0.5 + 2.2, z)
	tower.material_override = shell_material
	tower.add_to_group("comic_toon_surfaces")
	add_child(tower)

	var collision := StaticBody3D.new()
	collision.name = "District_Tower_%02d_Collision" % seed
	var collision_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, depth)
	collision_shape.shape = box
	collision.add_child(collision_shape)
	collision.position = Vector3(x, height * 0.5, z)
	add_child(collision)

	# A stepped crown and thin architectural cornice finish the skyline.
	var crown_height := clampf(height * 0.13, 3.2, 5.2)
	var crown := MeshInstance3D.new()
	crown.name = "District_Tower_Crown_%02d" % seed
	var crown_mesh := BoxMesh.new()
	crown_mesh.size = Vector3(width * 0.72, crown_height, depth * 0.72)
	crown.mesh = crown_mesh
	crown.scale = Vector3.ONE
	crown.position = Vector3(x, height + crown_height * 0.5 - 0.1, z)
	crown.material_override = _material(shell_material.albedo_color.lightened(0.13), false, "metal")
	crown.add_to_group("comic_toon_surfaces")
	add_child(crown)

	var crown_ring := MeshInstance3D.new()
	crown_ring.name = "District_Tower_CrownRing_%02d" % seed
	var ring_mesh := BoxMesh.new()
	ring_mesh.size = Vector3(width * 0.78, 0.35, depth * 0.78)
	crown_ring.mesh = ring_mesh
	crown_ring.scale = Vector3.ONE
	crown_ring.rotation_degrees = Vector3.ZERO
	crown_ring.position = Vector3(x, height + 0.18, z)
	crown_ring.material_override = _material(BUILDING_PALETTE[seed % BUILDING_PALETTE.size()].lightened(0.18), false, "metal")
	crown_ring.add_to_group("comic_toon_surfaces")
	add_child(crown_ring)

func _add_building_facade_details(x: float, z: float, width: float, depth: float, height: float, seed: int) -> void:
	var accents: Array[Color] = [Color(0.10, 0.78, 1.0), Color(1.0, 0.43, 0.24), Color(0.42, 0.94, 0.68), Color(0.78, 0.52, 1.0), Color(1.0, 0.73, 0.30)]
	var accent_color: Color = accents[seed % accents.size()]
	var trim := _material(accent_color.darkened(0.18), seed % 3 == 0, "metal")
	var storefront := _material(Color(0.014, 0.036, 0.082), false, "glass")
	storefront.roughness = 0.24
	storefront.metallic = 0.28
	var sill := _material(accent_color.lightened(0.12), seed % 4 == 0, "paint")
	# Slim structural fins sit on the chamfered tower corners instead of floating box trims.
	for side_x in [-1.0, 1.0]:
		for side_z in [-1.0, 1.0]:
			var fin := MeshInstance3D.new()
			fin.name = "Facade_CornerFin_%02d" % seed
			var fin_mesh := CylinderMesh.new()
			fin_mesh.top_radius = 0.055
			fin_mesh.bottom_radius = 0.09
			fin_mesh.height = height * 0.94
			fin_mesh.radial_segments = 8
			fin.mesh = fin_mesh
			fin.material_override = trim
			fin.position = Vector3(x + side_x * width * 0.36, height * 0.5, z + side_z * depth * 0.36)
			fin.add_to_group("comic_toon_surfaces")
			add_child(fin)
	# Bright crown fascia and narrow storefront glazing give the base a designed street scale.
	_add_box("Facade_CrownFront_%02d" % seed, Vector3(width * 0.76, 0.20, 0.18), Vector3(x, height + 0.10, z - depth * 0.40), sill, false)
	_add_box("Facade_CrownBack_%02d" % seed, Vector3(width * 0.76, 0.20, 0.18), Vector3(x, height + 0.10, z + depth * 0.40), sill, false)
	_add_box("Facade_StorefrontFront_%02d" % seed, Vector3(width * 0.62, 2.2, 0.08), Vector3(x, 1.25, z - depth * 0.45), storefront, false)
	_add_box("Facade_StorefrontBack_%02d" % seed, Vector3(width * 0.62, 2.2, 0.08), Vector3(x, 1.25, z + depth * 0.45), storefront, false)
	_add_box("Facade_StorefrontLeft_%02d" % seed, Vector3(0.08, 2.2, depth * 0.62), Vector3(x - width * 0.45, 1.25, z), storefront, false)
	_add_box("Facade_StorefrontRight_%02d" % seed, Vector3(0.08, 2.2, depth * 0.62), Vector3(x + width * 0.45, 1.25, z), storefront, false)
	# A subset of blocks receive distinct, low-cost lobby entrances and projecting canopies.
	if seed % 4 == 0:
		var entrance_z := z - depth * 0.5 - 0.15
		var entry_trim := _material(accent_color.lightened(0.22), seed % 8 == 0, "paint")
		_add_box("Facade_EntranceDoor_%02d" % seed, Vector3(1.20, 2.10, 0.10), Vector3(x, 1.08, entrance_z), storefront, false)
		_add_box("Facade_EntranceFrameLeft_%02d" % seed, Vector3(0.12, 2.32, 0.16), Vector3(x - 0.66, 1.17, entrance_z - 0.02), trim, false)
		_add_box("Facade_EntranceFrameRight_%02d" % seed, Vector3(0.12, 2.32, 0.16), Vector3(x + 0.66, 1.17, entrance_z - 0.02), trim, false)
		_add_box("Facade_EntranceCanopy_%02d" % seed, Vector3(2.10, 0.16, 0.82), Vector3(x, 2.34, entrance_z - 0.30), entry_trim, false)
		_add_box("Facade_EntranceSign_%02d" % seed, Vector3(1.42, 0.24, 0.10), Vector3(x, 2.58, entrance_z - 0.32), sill, false)
	# Alternate selected shops with projecting striped fabric awnings.
	if seed % 4 == 2:
		var awning_width := width * 0.78
		var awning_z := z - depth * 0.5 - 0.48
		_add_box("Facade_StorefrontAwning_%02d" % seed, Vector3(awning_width, 0.14, 0.82), Vector3(x, 2.40, awning_z), trim, false)
		var stripe_width := awning_width / 5.0
		for stripe_index in range(5):
			var stripe_material: Material = sill if stripe_index % 2 == 0 else storefront
			var stripe_x := x - awning_width * 0.5 + stripe_width * (float(stripe_index) + 0.5)
			_add_box("Facade_AwningStripe_%02d_%d" % [seed, stripe_index], Vector3(stripe_width * 0.92, 0.045, 0.76), Vector3(stripe_x, 2.49, awning_z), stripe_material, false)

func _add_rooftop_equipment(x: float, z: float, width: float, depth: float, height: float, seed: int, equipment_material: StandardMaterial3D, vent_material: StandardMaterial3D, beacon_material: StandardMaterial3D) -> void:
	# Low-poly HVAC housing, exhaust stack and a compact cyan locator beacon.
	_add_box("Rooftop_HVAC_%02d" % seed, Vector3(width * 0.36, 0.62, depth * 0.30), Vector3(x + width * 0.18, height + 0.48, z), equipment_material, false)
	var exhaust := MeshInstance3D.new()
	exhaust.name = "Rooftop_Exhaust_%02d" % seed
	var exhaust_mesh := CylinderMesh.new()
	exhaust_mesh.top_radius = 0.17
	exhaust_mesh.bottom_radius = 0.22
	exhaust_mesh.height = 0.68
	exhaust.mesh = exhaust_mesh
	exhaust.material_override = vent_material
	exhaust.position = Vector3(x - width * 0.28, height + 0.62, z + depth * 0.22)
	exhaust.add_to_group("comic_toon_surfaces")
	add_child(exhaust)
	_add_box("Rooftop_Beacon_%02d" % seed, Vector3(0.18, 0.42, 0.18), Vector3(x + width * 0.30, height + 0.66, z - depth * 0.22), beacon_material, false)
	# A few rooflines receive compact low-poly water tanks for a varied skyline.
	if seed % 3 == 1:
		var tank_center := Vector3(x - width * 0.18, height + 1.20, z - depth * 0.18)
		var tank_support_material := _material(Color(0.075, 0.12, 0.17), false, "metal")
		var tank_accent_material := _material(Color(0.12, 0.68, 0.82), true, "metal")
		for support_x in [-0.40, 0.40]:
			for support_z in [-0.40, 0.40]:
				_add_box("Rooftop_WaterTankLeg_%02d_%s_%s" % [seed, str(support_x), str(support_z)], Vector3(0.075, 0.62, 0.075), tank_center + Vector3(support_x, -0.89, support_z), tank_support_material, false)
		var tank := MeshInstance3D.new()
		tank.name = "Rooftop_WaterTank_%02d" % seed
		var tank_mesh := CylinderMesh.new()
		tank_mesh.top_radius = 0.52
		tank_mesh.bottom_radius = 0.62
		tank_mesh.height = 1.12
		tank_mesh.radial_segments = 12
		tank.mesh = tank_mesh
		tank.material_override = equipment_material
		tank.position = tank_center
		tank.add_to_group("comic_toon_surfaces")
		add_child(tank)
		var tank_cap := MeshInstance3D.new()
		tank_cap.name = "Rooftop_WaterTankCap_%02d" % seed
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.12
		cap_mesh.bottom_radius = 0.54
		cap_mesh.height = 0.14
		cap_mesh.radial_segments = 12
		tank_cap.mesh = cap_mesh
		tank_cap.material_override = tank_accent_material
		tank_cap.position = tank_center + Vector3(0.0, 0.60, 0.0)
		tank_cap.add_to_group("comic_toon_surfaces")
		add_child(tank_cap)

func _add_window_bands(x: float, z: float, width: float, depth: float, height: float, seed: int) -> void:
	var floors := mini(7, maxi(3, int((height - 4.0) / 4.8)))
	for floor_index in range(floors):
		var y := 3.0 + float(floor_index) * 4.35
		var pane_tint := Color(1.0, 0.82, 0.63, 1.0) if (seed + floor_index) % 4 == 0 else Color(0.72, 0.84, 1.0, 1.0)
		_queue_foreground_window(Vector3(width * 0.70, 1.05, 0.07), Vector3(x, y, z - depth * 0.43), pane_tint)
		_queue_foreground_window(Vector3(width * 0.70, 1.05, 0.07), Vector3(x, y, z + depth * 0.43), pane_tint)
		_queue_foreground_window(Vector3(0.07, 1.05, depth * 0.70), Vector3(x - width * 0.43, y, z), pane_tint)
		_queue_foreground_window(Vector3(0.07, 1.05, depth * 0.70), Vector3(x + width * 0.43, y, z), pane_tint)

func _queue_foreground_window(size: Vector3, position: Vector3, tint: Color) -> void:
	_foreground_window_transforms.append(Transform3D(Basis.from_scale(size), position))
	_foreground_window_colors.append(tint)

func _build_landmarks() -> void:
	var local_omni_count := 0
	for landmark in LANDMARKS:
		var position: Vector3 = landmark["position"]
		var name: String = landmark["name"]
		var tower_height := 26.0 if name == "Civic Spire" or name == "Skyline Exchange" else 16.0
		var accent := _material(Color(0.10, 0.78, 1.0), true, "metal")
		var shell := _material(Color(0.29, 0.38, 0.49), false, "concrete")
		var spire := MeshInstance3D.new()
		spire.name = name.replace(" ", "_") + "_Spire"
		var spire_mesh := CylinderMesh.new()
		spire_mesh.top_radius = 0.34
		spire_mesh.bottom_radius = 0.82
		spire_mesh.height = tower_height
		spire_mesh.radial_segments = 12
		spire.mesh = spire_mesh
		spire.scale = Vector3(2.6, 1.0, 2.6)
		spire.position = position + Vector3(0.0, tower_height * 0.5, 0.0)
		spire.material_override = shell
		spire.add_to_group("comic_toon_surfaces")
		add_child(spire)
		var crown := MeshInstance3D.new()
		crown.name = name.replace(" ", "_") + "_EnergyCrown"
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 0.72
		crown_mesh.height = 1.44
		crown.mesh = crown_mesh
		crown.scale = Vector3(0.75, 1.35, 0.75)
		crown.position = position + Vector3(0.0, tower_height + 0.72, 0.0)
		crown.material_override = accent
		crown.add_to_group("comic_toon_surfaces")
		add_child(crown)
		if name == "Civic Spire" or name == "Central Station":
			var beacon_light := OmniLight3D.new()
			beacon_light.name = name.replace(" ", "_") + "_BeaconLight"
			beacon_light.light_color = Color(0.30, 0.72, 1.0)
			beacon_light.light_energy = 0.58
			beacon_light.omni_range = 8.0
			beacon_light.shadow_enabled = false
			beacon_light.position = position + Vector3(0.0, tower_height + 0.8, 0.0)
			add_child(beacon_light)
			local_omni_count += 1
		var label := Label3D.new()
		label.text = name.to_upper()
		label.position = position + Vector3(0.0, tower_height + 3.0, 0.0)
		label.font_size = 48
		label.pixel_size = 0.012
		label.modulate = Color(0.45, 0.88, 1.0)
		label.outline_size = 10
		add_child(label)
		var entry := landmark.duplicate(true)
		entry["node"] = label
		discovered[landmark["id"]] = false
	_build_central_landmark_tower()
	print("CITY_LOCAL_LIGHTING=PASS|OMNI_LIGHTS=%d|SHADOWED_OMNI=0" % local_omni_count)

func _build_central_landmark_tower() -> void:
	var tier_mesh := BoxMesh.new()
	tier_mesh.size = Vector3.ONE
	var tier_dimensions: Array[Vector3] = [
		Vector3(22.0, 16.0, 20.0), Vector3(16.0, 22.0, 15.0),
		Vector3(12.0, 28.0, 11.0), Vector3(8.0, 22.0, 8.0),
		Vector3(3.0, 26.0, 3.0)
	]
	var tier_centres_y: Array[float] = [8.0, 27.0, 52.0, 77.0, 101.0]
	var tower_multi := MultiMesh.new()
	tower_multi.transform_format = MultiMesh.TRANSFORM_3D
	tower_multi.use_colors = true
	tower_multi.mesh = tier_mesh
	tower_multi.instance_count = tier_dimensions.size()
	for tier_index in range(tier_dimensions.size()):
		var dimensions: Vector3 = tier_dimensions[tier_index]
		tower_multi.set_instance_transform(tier_index, Transform3D(Basis.from_scale(dimensions), Vector3(0.0, tier_centres_y[tier_index], -150.0)))
		tower_multi.set_instance_color(tier_index, Color(0.70, 0.82, 1.0, 1.0) if tier_index % 2 == 0 else Color(1.0, 0.78, 0.58, 1.0))
	var tower_batch := MultiMeshInstance3D.new()
	tower_batch.name = "Central_Avenue_Landmark_Tower_Batch"
	tower_batch.multimesh = tower_multi
	tower_batch.material_override = _create_window_shader_material(Vector2(7.0, 22.0), 0.42, 1.72, 0.28)
	tower_batch.custom_aabb = AABB(Vector3(-18.0, 0.0, -166.0), Vector3(36.0, 116.0, 32.0))
	tower_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tower_batch)

	var ring_mesh := BoxMesh.new()
	ring_mesh.size = Vector3.ONE
	var ring_multi := MultiMesh.new()
	ring_multi.transform_format = MultiMesh.TRANSFORM_3D
	ring_multi.mesh = ring_mesh
	ring_multi.instance_count = 4
	var ring_y := 89.0
	var ring_transforms: Array[Transform3D] = [
		Transform3D(Basis.from_scale(Vector3(8.6, 0.24, 0.16)), Vector3(0.0, ring_y, -153.9)),
		Transform3D(Basis.from_scale(Vector3(8.6, 0.24, 0.16)), Vector3(0.0, ring_y, -146.1)),
		Transform3D(Basis.from_scale(Vector3(0.16, 0.24, 8.0)), Vector3(-4.3, ring_y, -150.0)),
		Transform3D(Basis.from_scale(Vector3(0.16, 0.24, 8.0)), Vector3(4.3, ring_y, -150.0))
	]
	for ring_index in range(ring_transforms.size()):
		ring_multi.set_instance_transform(ring_index, ring_transforms[ring_index])
	var ring_material := _material(Color(0.035, 0.72, 0.96), true, "metal")
	ring_material.emission = Color(0.035, 0.72, 0.96)
	ring_material.emission_energy_multiplier = 1.65
	var ring_batch := MultiMeshInstance3D.new()
	ring_batch.name = "Central_Avenue_Landmark_Cyan_Crown_Batch"
	ring_batch.multimesh = ring_multi
	ring_batch.material_override = ring_material
	ring_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_batch)
	print("CITY_CENTRAL_LANDMARK=PASS|TIERS=5|MULTIMESH_DRAWS=2|HEIGHT_M=114|Z_M=-150")

func _add_box(node_name: String, dimensions: Vector3, position: Vector3, material: Material, collision: bool) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = position
	mesh_instance.add_to_group("comic_toon_surfaces")
	add_child(mesh_instance)
	if collision:
		var body := StaticBody3D.new()
		body.name = node_name + "_Collision"
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = dimensions
		shape.shape = box
		body.position = position
		body.add_child(shape)
		add_child(body)

func _material(color: Color, emissive: bool = false, texture_kind: String = "concrete") -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3(3.0, 3.0, 1.0)
	if texture_kind == "asphalt":
		var generated_road := "res://assets/textures/generated/asphalt_road_albedo.png"
		material.albedo_texture = load(generated_road) if ResourceLoader.exists(generated_road) else load("res://materials/textures/asphalt_albedo.svg")
		material.normal_enabled = true
		material.normal_texture = load("res://materials/textures/asphalt_normal.svg")
		material.normal_scale = 0.32
	elif texture_kind == "concrete":
		material.albedo_texture = load("res://materials/textures/concrete_albedo.svg")

		material.normal_enabled = true
		material.normal_texture = load("res://materials/textures/concrete_normal.svg")
		material.normal_scale = 0.24
	if emissive:
		material.emission_enabled = true
		material.emission = color * 0.35
	EnvironmentArtDirection.apply_surface_profile(material, texture_kind)
	# Apply generated facade after the shared profile, which otherwise replaces albedo maps.
	if texture_kind == "glass":
		var facade := "res://assets/textures/generated/skyscraper_facade_albedo.png"
		if ResourceLoader.exists(facade):
			material.albedo_texture = load(facade)
			var emission_mask := "res://assets/textures/generated/skyscraper_facade_emission.png"
			if ResourceLoader.exists(emission_mask):
				material.emission_enabled = true
				material.emission = Color(0.72, 0.56, 0.38)
				material.emission_texture = load(emission_mask)
	return material

func set_waypoint(label: String, position: Vector3) -> void:
	waypoint_name = label
	waypoint_position = position
	if map_visible:
		_refresh_map_text()

func _set_landmark_waypoint(label: String, position: Vector3) -> void:
	set_waypoint(label, position)

func _clear_waypoint() -> void:
	set_waypoint("", Vector3.ZERO)

func pulse_scan() -> int:
	scan_time = 12.0
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	if hero == null:
		return 0
	var count := 0
	var nearest_distance := 100000.0
	var nearest: Dictionary = {}
	for landmark in LANDMARKS:
		var position: Vector3 = landmark["position"]
		var distance := hero.global_position.distance_to(position)
		if distance <= 90.0:
			discovered[landmark["id"]] = true
			count += 1
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = landmark
	if not nearest.is_empty() and waypoint_name.is_empty():
		set_waypoint(str(nearest["name"]), nearest["position"])
	_refresh_map_text()
	return count

func toggle_map() -> void:
	map_visible = not map_visible
	map_layer.visible = map_visible
	if map_visible:
		_refresh_map_text()

func accept_next_mission() -> bool:
	if not active_mission.is_empty():
		return false
	var mission: Dictionary = MISSION_ROTATION[mission_index % MISSION_ROTATION.size()].duplicate(true)
	mission_index += 1
	active_mission = mission
	mission_phase = "approach"
	set_waypoint("FACILITY: " + str(mission["title"]), mission["destination"])
	return true

func _complete_mission() -> void:
	credits += int(active_mission["reward"])
	completed_missions += 1
	var hero := get_tree().get_first_node_in_group("player")
	if hero != null:
		var skins := hero.get_node_or_null("SkinUnlockSystem")
		if skins != null:
			skins.call("record_mission_completed")
	active_mission.clear()
	mission_phase = "idle"
	mission_hostiles.clear()
	waypoint_name = ""
	waypoint_position = Vector3.ZERO

func get_navigation_text() -> String:
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	var nav := "NO WAYPOINT"
	if hero != null and not waypoint_name.is_empty():
		var distance := hero.global_position.distance_to(waypoint_position)
		var direction := waypoint_position - hero.global_position
		var bearing := rad_to_deg(atan2(direction.x, direction.z))
		nav = "%s  %dm  %03d°" % [waypoint_name, roundi(distance), posmod(roundi(bearing), 360)]
	var mission_text := "NO ACTIVE INCIDENT"
	if not active_mission.is_empty():
		mission_text = "%s  %s  +%d CR" % [active_mission["title"], "CLEAR HOSTILES" if mission_phase == "clear" else "ENTER FACILITY", active_mission["reward"]]
	return "NAV  %s\n%s  |  CREDITS %d" % [nav, mission_text, credits]

func get_district_status() -> Dictionary:
	return {
		"landmarks": LANDMARKS.size(),
		"discovered": discovered.values().count(true),
		"mission_active": not active_mission.is_empty(),
		"completed_missions": completed_missions,
		"credits": credits
	}

func _build_map_overlay() -> void:
	map_layer = CanvasLayer.new()
	map_layer.layer = 8
	add_child(map_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	var map_width := clampf(get_viewport().get_visible_rect().size.x - 32.0, 240.0, 620.0)
	panel.custom_minimum_size = Vector2(map_width, 0.0)
	map_layer.add_child(panel)

	var column := VBoxContainer.new()
	panel.add_child(column)
	map_label = Label.new()
	map_label.add_theme_font_size_override("font_size", 20)
	map_label.add_theme_color_override("font_color", Color(0.72, 0.91, 1.0))
	map_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_label.custom_minimum_size = Vector2(map_width - 24.0, 120.0)
	column.add_child(map_label)

	var waypoint_title := Label.new()
	waypoint_title.text = "CUSTOM WAYPOINTS  //  SELECT A LANDMARK"
	waypoint_title.add_theme_font_size_override("font_size", 16)
	column.add_child(waypoint_title)
	var waypoint_scroll := ScrollContainer.new()
	waypoint_scroll.custom_minimum_size = Vector2(map_width - 24.0, 170.0)
	waypoint_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(waypoint_scroll)
	var waypoint_list := VBoxContainer.new()
	waypoint_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	waypoint_scroll.add_child(waypoint_list)

	for landmark in LANDMARKS:
		var landmark_name := str(landmark["name"])
		var landmark_position: Vector3 = landmark["position"]
		var waypoint_button := Button.new()
		waypoint_button.text = "SET WAYPOINT  •  " + landmark_name.to_upper()
		waypoint_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		waypoint_button.pressed.connect(_set_landmark_waypoint.bind(landmark_name, landmark_position))
		waypoint_list.add_child(waypoint_button)

	var clear_button := Button.new()
	clear_button.text = "CLEAR CUSTOM WAYPOINT"
	clear_button.pressed.connect(_clear_waypoint)
	column.add_child(clear_button)
	map_layer.visible = false

func _refresh_map_text() -> void:
	if map_label == null:
		return
	var lines := PackedStringArray(["MERIDIAN DISTRICT  //  FIELD MAP", ""])
	for landmark in LANDMARKS:
		var seen := bool(discovered.get(landmark["id"], false))
		lines.append("%s  %s" % ["[FOUND]" if seen else "[UNSCANNED]", landmark["name"]])
	lines.append("")
	var scan_status := "ACTIVE  %.1fs" % scan_time if scan_time > 0.0 else "READY"
	lines.append("PULSE SCAN: " + scan_status)
	lines.append("INCIDENTS COMPLETED: %d" % completed_missions)
	lines.append("CREDITS: %d" % credits)
	lines.append("Select a landmark below to set a waypoint. Use PULSE to reveal nearby sites.")
	lines.append("ACTIVE WAYPOINT: " + (waypoint_name if not waypoint_name.is_empty() else "NONE"))
	map_label.text = "\n".join(lines)
