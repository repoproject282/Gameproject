extends RefCounted
## Original Meridian architecture kit: authored multi-surface meshes, not primitive tower stand-ins.
## Geometry is grouped into four material surfaces per building to bound mobile draw calls.

const EnvironmentArtDirection = preload("res://scripts/environment_art_direction.gd")
const SURFACE_KEYS: Array[String] = ["stone", "glass", "metal", "accent"]
const VARIANT_NAMES: Array[String] = ["CIVIC_DECO", "GLASS_EXCHANGE", "FOUNDRY_LOFT", "MERIDIAN_RESIDENCE"]
const GRID: Array[float] = [-48.0, -24.0, 24.0, 48.0]
const LOD_SWITCH_DISTANCE := 50.0
const LOD_HYSTERESIS_DISTANCE := 2.0
const LOD_MAX_DISTANCE := 220.0
const LOD_MAX_HYSTERESIS_DISTANCE := 12.0

static func apply(city: Node3D) -> Dictionary:
	if city == null:
		return {"passed": false}
	_remove_old_tower_visuals(city)
	var total_windows := 0
	var total_triangles := 0
	var total_lod_triangles := 0
	var collision_count := 0
	var lod_pair_count := 0
	var variants: Dictionary = {}
	for index in range(16):
		var x := GRID[int(index / 4)]
		var z := GRID[index % 4]
		var height := 34.0 + float((index * 7) % 5) * 7.0
		var width := 13.8 + float(index % 3) * 1.5
		var depth := 12.5 + float((index + 1) % 3) * 1.35
		var variant := index % VARIANT_NAMES.size()
		var building := _build_tower(index, width, height, depth, variant)
		building.position = Vector3(x, 0.0, z)
		city.add_child(building)
		total_windows += int(building.get_meta("window_count", 0))
		total_triangles += int(building.get_meta("triangle_count", 0))
		total_lod_triangles += int(building.get_meta("lod_triangle_count", 0))
		lod_pair_count += int(building.get_meta("lod_pair_ready", false))
		variants[VARIANT_NAMES[variant]] = true
		if _update_tower_collision(city, index, x, z, width, depth, height):
			collision_count += 1
		_add_rooftop_beacon(city, index, x, z, height)
	var tree_metrics := _upgrade_trees(city)
	var passed := total_windows >= 1400 and total_triangles >= 120000 and collision_count == 16
	passed = passed and variants.size() == 4 and int(tree_metrics["anchors"]) == 6
	passed = passed and lod_pair_count == 16 and total_lod_triangles * 3 < total_triangles
	passed = passed and city.get_node_or_null("MeridianArchitecture_Building_00") != null
	print("CITY_ARCHITECTURE_UPGRADE=%s|BUILDINGS=16|VARIANTS=%d|FACADE_WINDOWS=%d|TRIANGLES=%d|HIGH_BATCHES=%d|LOW_LOD_TRIANGLES=%d|LOD_PAIRS=%d|TREE_CLUSTERS=%d|COLLISION_BODIES=%d" % [
		"PASS" if passed else "FAIL", variants.size(), total_windows, total_triangles,
		16 * SURFACE_KEYS.size(), total_lod_triangles, lod_pair_count, int(tree_metrics["clusters"]), collision_count
	])
	if not passed:
		push_error("Meridian architecture inventory did not meet its geometry or foliage target.")
	return {"passed": passed, "buildings": 16, "variants": variants.size(),
		"windows": total_windows, "triangles": total_triangles, "lod_triangles": total_lod_triangles,
		"lod_pairs": lod_pair_count, "batches": 16 * SURFACE_KEYS.size(), "tree_clusters": tree_metrics["clusters"],
		"collision_bodies": collision_count}

static func _remove_old_tower_visuals(city: Node3D) -> void:
	var legacy_prefixes: Array[String] = [
		"District_TaperedTower_", "District_Tower_Crown_", "District_Tower_CrownRing_",
		"Facade_CornerFin_", "Facade_Crown", "Facade_Storefront", "Facade_Entrance",
		"Facade_AwningStripe_", "Facade_StorefrontAwning_", "Facade_Glass_",
		"Rooftop_HVAC_", "Rooftop_Exhaust_", "Rooftop_Beacon_",
		"Rooftop_WaterTank_", "Rooftop_WaterTankLeg_", "Rooftop_WaterTankCap_",
		"StreetTree_Trunk_"
	]
	for child in city.get_children():
		var child_name := str(child.name)
		if child_name.begins_with("District_Tower_Podium_"):
			var podium := child as Node3D
			if podium != null:
				podium.visible = false
		elif child_name.begins_with("StreetTree_Crown_"):
			child.free()
		else:
			for prefix in legacy_prefixes:
				if child_name.begins_with(prefix):
					child.free()
					break

static func _build_tower(index: int, width: float, height: float, depth: float, variant: int) -> Node3D:
	var root := Node3D.new()
	root.name = "MeridianArchitecture_Building_%02d" % index
	root.set_meta("variant", VARIANT_NAMES[variant])
	var shell_colours: Array[Color] = [
		Color(0.50, 0.49, 0.46), Color(0.27, 0.36, 0.43),
		Color(0.45, 0.32, 0.25), Color(0.56, 0.52, 0.45)
	]
	var accent_colours: Array[Color] = [
		Color(0.12, 0.44, 0.56), Color(0.18, 0.46, 0.62),
		Color(0.63, 0.34, 0.20), Color(0.31, 0.45, 0.41)
	]
	var stone_kind := "brick" if variant == 2 else "concrete"
	var materials := {
		"stone": _make_material(shell_colours[variant], stone_kind, 0.02, 0.90),
		"glass": _make_material(Color(0.14, 0.23, 0.31), "glass", 0.24, 0.19),
		"metal": _make_material(Color(0.14, 0.19, 0.24), "metal", 0.70, 0.39),
		"accent": _make_material(accent_colours[variant], "paint", 0.32, 0.43)
	}
	var tools: Dictionary = {}
	for key in SURFACE_KEYS:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(materials[key])
		tools[key] = tool
	var stone := tools["stone"] as SurfaceTool
	var glass := tools["glass"] as SurfaceTool
	var metal := tools["metal"] as SurfaceTool
	var accent := tools["accent"] as SurfaceTool
	var chamfer := 1.05 if variant != 1 else 1.55
	_append_chamfered_shell(stone, width, depth, 0.0, height, chamfer)
	_append_box(stone, Vector3(0.0, 0.62, 0.0), Vector3(width + 0.65, 1.24, depth + 0.65))
	_append_box(metal, Vector3(0.0, 1.38, 0.0), Vector3(width + 0.82, 0.14, depth + 0.82))
	var floors := clampi(int((height - 5.0) / 3.55), 7, 15)
	var total_windows := 0
	for side in range(4):
		var span := width if side < 2 else depth
		var columns := clampi(int(span / 2.8), 4, 6)
		var yaw := 0.0 if side < 2 else PI * 0.5
		var normal := Vector3.BACK if side == 0 else (Vector3.FORWARD if side == 1 else (Vector3.LEFT if side == 2 else Vector3.RIGHT))
		var axis_x := Basis(Vector3.UP, yaw) * Vector3.RIGHT
		var face_center := Vector3(0.0, 0.0, -depth * 0.5) if side == 0 else (Vector3(0.0, 0.0, depth * 0.5) if side == 1 else (Vector3(-width * 0.5, 0.0, 0.0) if side == 2 else Vector3(width * 0.5, 0.0, 0.0)))
		for floor_index in range(floors):
			var y := 4.25 + float(floor_index) * 3.55
			_append_box(accent, face_center + Vector3(0.0, y - 1.72, 0.0) + normal * 0.10, Vector3(span * 0.88, 0.075, 0.18), yaw)
			for column in range(columns):
				var fraction := (float(column) + 0.5) / float(columns) - 0.5
				var center := face_center + Vector3(0.0, y, 0.0) + axis_x * (fraction * span * 0.78)
				var window_width := minf(1.55, span * 0.72 / float(columns))
				_append_window(glass, metal, accent, center, window_width, 1.78, yaw, normal)
				total_windows += 1
				if variant in [1, 3] and side == 0 and floor_index % 3 == 1 and column % 2 == 0:
					_append_balcony(metal, center, window_width, yaw, normal)
		for fin_index in [-1.0, 1.0]:
			var fin_offset: float = float(fin_index)
			var fin_center: Vector3 = face_center + axis_x * (fin_offset * span * 0.445) + Vector3(0.0, height * 0.5, 0.0) + normal * 0.13
			_append_box(metal, fin_center, Vector3(0.20, height * 0.96, 0.28), yaw)
		var lobby_center := face_center + Vector3(0.0, 1.95, 0.0) + normal * 0.12
		_append_window(glass, metal, accent, lobby_center, span * 0.52, 2.15, yaw, normal)
		total_windows += 1
	_append_box(stone, Vector3(0.0, height - 0.22, 0.0), Vector3(width * 0.96, 0.44, depth * 0.96))
	_append_box(stone, Vector3(0.0, height + 0.48, -depth * 0.48), Vector3(width, 0.96, 0.34))
	_append_box(stone, Vector3(0.0, height + 0.48, depth * 0.48), Vector3(width, 0.96, 0.34))
	_append_box(stone, Vector3(-width * 0.48, height + 0.48, 0.0), Vector3(0.34, 0.96, depth * 0.90))
	_append_box(stone, Vector3(width * 0.48, height + 0.48, 0.0), Vector3(0.34, 0.96, depth * 0.90))
	_append_box(metal, Vector3(-width * 0.22, height + 1.05, depth * 0.12), Vector3(width * 0.23, 1.06, depth * 0.28))
	_append_box(metal, Vector3(width * 0.20, height + 0.78, -depth * 0.16), Vector3(width * 0.18, 0.62, depth * 0.24))
	for vent_index in range(6):
		_append_box(accent, Vector3(-width * 0.22 + float(vent_index) * 0.52, height + 1.04, depth * 0.265), Vector3(0.11, 0.64, 0.06))
	match variant:
		0:
			for tier in range(4):
				var factor := 0.80 - float(tier) * 0.15
				_append_box(stone, Vector3(0.0, height + 1.10 + float(tier) * 0.72, 0.0), Vector3(width * factor, 0.42, depth * factor))
			_append_box(metal, Vector3(0.0, height + 3.65, 0.0), Vector3(0.22, 2.1, 0.22))
		1:
			for fin_index in range(9):
				var fin_x := -width * 0.40 + float(fin_index) * width * 0.10
				_append_box(metal, Vector3(fin_x, height + 1.70, -depth * 0.50), Vector3(0.10, 3.0, 0.22))
				_append_box(metal, Vector3(fin_x, height + 1.70, depth * 0.50), Vector3(0.10, 3.0, 0.22))
		2:
			for support_index in range(5):
				var support_x := -width * 0.34 + float(support_index) * width * 0.17
				_append_box(metal, Vector3(support_x, height + 1.40, 0.0), Vector3(0.20, 2.7, 0.20))
				_append_box(accent, Vector3(support_x, height + 2.78, 0.0), Vector3(0.34, 0.14, depth * 0.55))
			for pipe_index in range(3):
				_append_box(metal, Vector3(-width * 0.30 + float(pipe_index) * width * 0.30, height + 0.85, -depth * 0.22), Vector3(0.18, 1.55, 0.18))
		3:
			for pergola_index in range(7):
				var pergola_x := -width * 0.40 + float(pergola_index) * width * 0.133
				_append_box(metal, Vector3(pergola_x, height + 1.25, 0.0), Vector3(0.12, 1.7, depth * 0.68))
			_append_box(accent, Vector3(0.0, height + 2.08, 0.0), Vector3(width * 0.84, 0.14, depth * 0.74))
	var assembled := ArrayMesh.new()
	for key in SURFACE_KEYS:
		var tool := tools[key] as SurfaceTool
		tool.generate_normals()
		tool.index()
		tool.commit(assembled)
	var triangle_count := 0
	for surface_index in range(assembled.get_surface_count()):
		var surface_arrays: Array = assembled.surface_get_arrays(surface_index)
		var surface_indices: PackedInt32Array = surface_arrays[Mesh.ARRAY_INDEX]
		if surface_indices.size() > 0:
			triangle_count += int(surface_indices.size() / 3)
		else:
			var surface_vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
			triangle_count += int(surface_vertices.size() / 3)
	var surface := MeshInstance3D.new()
	surface.name = "Architecture_Surface"
	surface.mesh = assembled
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Compatibility renderer cannot blend visibility-range fades; paired thresholds use hysteresis.
	surface.visibility_range_end = LOD_SWITCH_DISTANCE
	surface.visibility_range_end_margin = LOD_HYSTERESIS_DISTANCE
	surface.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	surface.add_to_group("comic_toon_surfaces")
	root.add_child(surface)

	var low_lod := _build_tower_lod_surface(width, height, depth, variant, materials)
	root.add_child(low_lod)
	var low_lod_triangles := int(low_lod.get_meta("triangle_count", 0))
	root.set_meta("window_count", total_windows)
	root.set_meta("triangle_count", triangle_count)
	root.set_meta("lod_triangle_count", low_lod_triangles)
	root.set_meta("lod_pair_ready", low_lod.mesh != null and low_lod_triangles > 0 \
		and is_equal_approx(surface.visibility_range_end, LOD_SWITCH_DISTANCE) \
		and is_equal_approx(surface.visibility_range_end_margin, LOD_HYSTERESIS_DISTANCE) \
		and surface.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED \
		and is_equal_approx(low_lod.visibility_range_begin, LOD_SWITCH_DISTANCE) \
		and is_equal_approx(low_lod.visibility_range_begin_margin, LOD_HYSTERESIS_DISTANCE) \
		and low_lod.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED \
		and low_lod.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	return root

static func _build_tower_lod_surface(width: float, height: float, depth: float, variant: int, materials: Dictionary) -> MeshInstance3D:
	# Far skyline keeps four material identities and the architectural rhythm, replacing
	# close-range window frames and balcony rails with larger glazed bays and simpler mullions.
	var tools: Dictionary = {}
	for key in SURFACE_KEYS:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(materials[key])
		tools[key] = tool
	var stone := tools["stone"] as SurfaceTool
	var glass := tools["glass"] as SurfaceTool
	var metal := tools["metal"] as SurfaceTool
	var accent := tools["accent"] as SurfaceTool
	var chamfer := 1.05 if variant != 1 else 1.55
	_append_chamfered_shell(stone, width, depth, 0.0, height, chamfer)
	_append_box(stone, Vector3(0.0, 0.62, 0.0), Vector3(width + 0.65, 1.24, depth + 0.65))
	_append_box(metal, Vector3(0.0, 1.38, 0.0), Vector3(width + 0.82, 0.14, depth + 0.82))
	var floors := clampi(int((height - 4.0) / 6.4), 4, 8)
	for side in range(4):
		var span := width if side < 2 else depth
		var yaw := 0.0 if side < 2 else PI * 0.5
		var normal := Vector3.BACK if side == 0 else (Vector3.FORWARD if side == 1 else (Vector3.LEFT if side == 2 else Vector3.RIGHT))
		var axis_x := Basis(Vector3.UP, yaw) * Vector3.RIGHT
		var face_center := Vector3(0.0, 0.0, -depth * 0.5) if side == 0 else (Vector3(0.0, 0.0, depth * 0.5) if side == 1 else (Vector3(-width * 0.5, 0.0, 0.0) if side == 2 else Vector3(width * 0.5, 0.0, 0.0)) )
		_append_box(metal, face_center + normal * 0.13 + Vector3(0.0, height * 0.5, 0.0), Vector3(0.16, height * 0.96, 0.22), yaw)
		for floor_index in range(floors):
			var y := 4.25 + float(floor_index) * 6.4
			_append_box(accent, face_center + Vector3(0.0, y - 2.55, 0.0) + normal * 0.10, Vector3(span * 0.87, 0.10, 0.16), yaw)
			for column in range(3):
				var fraction := (float(column) + 0.5) / 3.0 - 0.5
				var center := face_center + Vector3(0.0, y, 0.0) + axis_x * (fraction * span * 0.76)
				var window_width := minf(2.55, span * 0.70 / 3.0)
				_append_box(glass, center + normal * 0.045, Vector3(window_width, 1.78, 0.10), yaw)
				_append_box(metal, center + normal * 0.11, Vector3(0.065, 1.78, 0.15), yaw)
		var lobby_center := face_center + Vector3(0.0, 1.95, 0.0) + normal * 0.12
		_append_box(glass, lobby_center, Vector3(span * 0.52, 2.15, 0.12), yaw)
	_append_box(stone, Vector3(0.0, height - 0.22, 0.0), Vector3(width * 0.96, 0.44, depth * 0.96))
	_append_box(stone, Vector3(0.0, height + 0.48, -depth * 0.48), Vector3(width, 0.96, 0.34))
	_append_box(stone, Vector3(0.0, height + 0.48, depth * 0.48), Vector3(width, 0.96, 0.34))
	_append_box(stone, Vector3(-width * 0.48, height + 0.48, 0.0), Vector3(0.34, 0.96, depth * 0.90))
	_append_box(stone, Vector3(width * 0.48, height + 0.48, 0.0), Vector3(0.34, 0.96, depth * 0.90))
	match variant:
		0:
			for tier in range(3):
				var factor := 0.82 - float(tier) * 0.19
				_append_box(stone, Vector3(0.0, height + 1.05 + float(tier) * 0.78, 0.0), Vector3(width * factor, 0.36, depth * factor))
		1:
			_append_box(metal, Vector3(0.0, height + 1.25, 0.0), Vector3(width * 0.82, 0.18, 0.22))
		2:
			for pipe_index in range(2):
				_append_box(metal, Vector3(-width * 0.24 + float(pipe_index) * width * 0.48, height + 0.82, -depth * 0.20), Vector3(0.16, 1.42, 0.16))
		3:
			_append_box(accent, Vector3(0.0, height + 1.95, 0.0), Vector3(width * 0.82, 0.14, depth * 0.72))
	var assembled := ArrayMesh.new()
	for key in SURFACE_KEYS:
		var tool := tools[key] as SurfaceTool
		tool.generate_normals()
		tool.index()
		tool.commit(assembled)
	var triangle_count := 0
	for surface_index in range(assembled.get_surface_count()):
		var surface_arrays: Array = assembled.surface_get_arrays(surface_index)
		var surface_indices: PackedInt32Array = surface_arrays[Mesh.ARRAY_INDEX]
		if surface_indices.size() > 0:
			triangle_count += int(surface_indices.size() / 3)
		else:
			var surface_vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
			triangle_count += int(surface_vertices.size() / 3)
	var instance := MeshInstance3D.new()
	instance.name = "Architecture_LowLOD_Surface"
	instance.mesh = assembled
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_begin = LOD_SWITCH_DISTANCE
	instance.visibility_range_begin_margin = LOD_HYSTERESIS_DISTANCE
	instance.visibility_range_end = LOD_MAX_DISTANCE
	instance.visibility_range_end_margin = LOD_MAX_HYSTERESIS_DISTANCE
	instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	instance.add_to_group("comic_toon_surfaces")
	instance.set_meta("triangle_count", triangle_count)
	return instance

static func _append_window(glass: SurfaceTool, metal: SurfaceTool, accent: SurfaceTool, center: Vector3, width: float, height: float, yaw: float, normal: Vector3) -> void:
	var axis_x := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	_append_box(glass, center + normal * 0.045, Vector3(width, height, 0.10), yaw)
	var frame_center := center + normal * 0.13
	_append_box(metal, frame_center + Vector3(0.0, height * 0.5 + 0.045, 0.0), Vector3(width + 0.16, 0.09, 0.18), yaw)
	_append_box(metal, frame_center + Vector3(0.0, -height * 0.5 - 0.045, 0.0), Vector3(width + 0.16, 0.09, 0.18), yaw)
	_append_box(metal, frame_center + axis_x * (width * 0.5 + 0.045), Vector3(0.09, height + 0.12, 0.18), yaw)
	_append_box(metal, frame_center - axis_x * (width * 0.5 + 0.045), Vector3(0.09, height + 0.12, 0.18), yaw)
	_append_box(metal, frame_center, Vector3(0.055, height, 0.16), yaw)
	_append_box(accent, center + Vector3(0.0, -height * 0.5 - 0.13, 0.0) + normal * 0.18, Vector3(width + 0.24, 0.12, 0.30), yaw)

static func _append_balcony(metal: SurfaceTool, center: Vector3, width: float, yaw: float, normal: Vector3) -> void:
	var axis_x := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var slab_center := center + normal * 0.70 + Vector3(0.0, -1.02, 0.0)
	_append_box(metal, slab_center, Vector3(width + 0.70, 0.16, 1.24), yaw)
	var rail_center := center + normal * 1.20 + Vector3(0.0, -0.44, 0.0)
	_append_box(metal, rail_center + Vector3(0.0, 0.38, 0.0), Vector3(width + 0.62, 0.06, 0.07), yaw)
	for post_index in range(7):
		var along := -0.5 + float(post_index) / 6.0
		_append_box(metal, rail_center + axis_x * (along * (width + 0.56)) + Vector3(0.0, 0.18, 0.0), Vector3(0.05, 0.42, 0.07), yaw)

static func _append_chamfered_shell(tool: SurfaceTool, width: float, depth: float, bottom_y: float, top_y: float, chamfer: float) -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var points: Array[Vector2] = [
		Vector2(-hw + chamfer, -hd), Vector2(hw - chamfer, -hd),
		Vector2(hw, -hd + chamfer), Vector2(hw, hd - chamfer),
		Vector2(hw - chamfer, hd), Vector2(-hw + chamfer, hd),
		Vector2(-hw, hd - chamfer), Vector2(-hw, -hd + chamfer)
	]
	for index in range(points.size()):
		var a: Vector2 = points[index]
		var b: Vector2 = points[(index + 1) % points.size()]
		_append_quad(tool, Vector3(a.x, bottom_y, a.y), Vector3(a.x, top_y, a.y),
			Vector3(b.x, top_y, b.y), Vector3(b.x, bottom_y, b.y),
			Vector2(1.0, maxf(1.0, (top_y - bottom_y) * 0.055)))

static func _append_box(tool: SurfaceTool, center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var half := size * 0.5
	var corners: Array[Vector3] = [
		Vector3(-half.x, -half.y, -half.z), Vector3(half.x, -half.y, -half.z),
		Vector3(half.x, half.y, -half.z), Vector3(-half.x, half.y, -half.z),
		Vector3(-half.x, -half.y, half.z), Vector3(half.x, -half.y, half.z),
		Vector3(half.x, half.y, half.z), Vector3(-half.x, half.y, half.z)
	]
	var faces: Array = [
		[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3],
		[1, 2, 6, 5], [0, 1, 5, 4], [3, 7, 6, 2]
	]
	var indices: Array[int] = [0, 1, 2, 0, 2, 3]
	var uvs: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0)]
	var basis := Basis(Vector3.UP, yaw)
	for face_value in faces:
		var face: Array = face_value
		for vertex_index in indices:
			tool.set_uv(uvs[vertex_index])
			tool.add_vertex(center + basis * corners[int(face[vertex_index])])

static func _append_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv_scale: Vector2) -> void:
	var vertices: Array[Vector3] = [a, b, c, d]
	var uvs: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.0, uv_scale.y), Vector2(uv_scale.x, uv_scale.y), Vector2(uv_scale.x, 0.0)]
	var indices: Array[int] = [0, 1, 2, 0, 2, 3]
	for vertex_index in indices:
		tool.set_uv(uvs[vertex_index])
		tool.add_vertex(vertices[vertex_index])

static func _make_material(color: Color, texture_kind: String, metallic_value: float, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	EnvironmentArtDirection.apply_surface_profile(material, texture_kind)
	material.albedo_color = color
	material.metallic = metallic_value
	material.roughness = roughness_value
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if texture_kind == "paint":
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.10
	return material

static func _update_tower_collision(city: Node3D, index: int, x: float, z: float, width: float, depth: float, height: float) -> bool:
	var body := city.get_node_or_null("District_Tower_%02d_Collision" % index) as StaticBody3D
	if body == null:
		push_error("Missing tower collision body for architecture index %d." % index)
		return false

	# Resolve by node type rather than relying on the default child name in legacy generated bodies.
	var collision_shape: CollisionShape3D
	for child in body.get_children():
		if child is CollisionShape3D:
			collision_shape = child as CollisionShape3D
			break
	if collision_shape == null:
		collision_shape = CollisionShape3D.new()
		collision_shape.name = "CollisionShape3D"
		body.add_child(collision_shape)

	# The authored towers are chamfered rectangular shells, so a box collider is a closer
	# approximation than the old cylinder and includes a small margin around the facade.
	var box := collision_shape.shape as BoxShape3D
	if box == null:
		box = BoxShape3D.new()
		collision_shape.shape = box
	box.size = Vector3(width + 0.65, height + 2.5, depth + 0.65)
	collision_shape.disabled = false
	body.position = Vector3(x, height * 0.5, z)
	return collision_shape.get_parent() == body and not collision_shape.disabled \
		and box.size.x > 0.0 and box.size.y > 0.0 and box.size.z > 0.0

static func _add_rooftop_beacon(city: Node3D, index: int, x: float, z: float, height: float) -> void:
	var root := Node3D.new()
	root.name = "Rooftop_Beacon_%02d" % index
	root.position = Vector3(x, height + 2.8, z)
	var support := MeshInstance3D.new()
	var support_mesh := CylinderMesh.new()
	support_mesh.top_radius = 0.16
	support_mesh.bottom_radius = 0.25
	support_mesh.height = 0.55
	support_mesh.radial_segments = 16
	support.mesh = support_mesh
	support.position.y = -0.24
	support.material_override = _make_material(Color(0.08, 0.14, 0.20), "metal", 0.72, 0.36)
	root.add_child(support)
	var beacon := MeshInstance3D.new()
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.24
	beacon_mesh.height = 0.48
	beacon_mesh.radial_segments = 20
	beacon_mesh.rings = 12
	beacon.mesh = beacon_mesh
	beacon.position.y = 0.18
	var beacon_material := StandardMaterial3D.new()
	beacon_material.albedo_color = Color(0.18, 0.76, 0.94)
	beacon_material.emission_enabled = true
	beacon_material.emission = Color(0.10, 0.70, 0.96)
	beacon_material.emission_energy_multiplier = 1.4
	beacon_material.roughness = 0.22
	beacon.material_override = beacon_material
	root.add_child(beacon)
	var light := OmniLight3D.new()
	light.light_color = Color(0.12, 0.68, 0.96)
	light.light_energy = 0.30
	light.omni_range = 7.0
	light.shadow_enabled = false
	root.add_child(light)
	city.add_child(root)

static func _upgrade_trees(city: Node3D) -> Dictionary:
	var positions: Array[Vector3] = []
	for index in range(6):
		var x := -54.0 + float(index) * 21.6
		var z := -14.0 if index % 2 == 0 else 14.0
		var position := Vector3(x, 0.0, z)
		positions.append(position)
		var anchor := Node3D.new()
		anchor.name = "StreetTree_Crown_%02d" % index
		anchor.position = position
		city.add_child(anchor)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.15
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 2.85
	trunk_mesh.radial_segments = 18
	var trunks := MultiMesh.new()
	trunks.transform_format = MultiMesh.TRANSFORM_3D
	trunks.mesh = trunk_mesh
	trunks.instance_count = positions.size()
	for index in range(positions.size()):
		trunks.set_instance_transform(index, Transform3D(Basis(), positions[index] + Vector3(0.0, 1.42, 0.0)))
	var trunk_instance := MultiMeshInstance3D.new()
	trunk_instance.name = "Meridian_TreeTrunks_MultiMesh"
	trunk_instance.multimesh = trunks
	trunk_instance.material_override = _make_material(Color(0.24, 0.15, 0.10), "wood", 0.0, 0.88)
	trunk_instance.add_to_group("comic_toon_surfaces")
	city.add_child(trunk_instance)
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.0
	leaf_mesh.height = 2.0
	leaf_mesh.radial_segments = 24
	leaf_mesh.rings = 16
	var leaf_offsets: Array[Vector3] = [
		Vector3(0.0, 3.55, 0.0), Vector3(-0.88, 3.10, 0.10),
		Vector3(0.84, 3.18, -0.15), Vector3(0.0, 3.05, 0.88),
		Vector3(0.0, 3.18, -0.86), Vector3(0.0, 4.22, -0.06)
	]
	var leaf_scales: Array[Vector3] = [
		Vector3(1.12, 0.85, 1.02), Vector3(0.82, 0.72, 0.86),
		Vector3(0.84, 0.76, 0.88), Vector3(0.82, 0.70, 0.82),
		Vector3(0.80, 0.72, 0.80), Vector3(0.72, 0.74, 0.76)
	]
	var leaves_multi := MultiMesh.new()
	leaves_multi.transform_format = MultiMesh.TRANSFORM_3D
	leaves_multi.use_colors = true
	leaves_multi.mesh = leaf_mesh
	leaves_multi.instance_count = positions.size() * leaf_offsets.size()
	var leaf_colours: Array[Color] = [Color(0.34, 0.48, 0.36), Color(0.29, 0.43, 0.32), Color(0.40, 0.52, 0.37)]
	var leaf_index := 0
	for tree_index in range(positions.size()):
		for cluster_index in range(leaf_offsets.size()):
			var offset: Vector3 = leaf_offsets[cluster_index]
			var scale_value: Vector3 = leaf_scales[cluster_index]
			var transform := Transform3D(Basis().scaled(scale_value), positions[tree_index] + offset)
			leaves_multi.set_instance_transform(leaf_index, transform)
			leaves_multi.set_instance_color(leaf_index, leaf_colours[(tree_index + cluster_index) % leaf_colours.size()])
			leaf_index += 1
	var leaves := MultiMeshInstance3D.new()
	leaves.name = "Meridian_TreeCanopies_MultiMesh"
	leaves.multimesh = leaves_multi
	var foliage := _make_material(Color.WHITE, "foliage", 0.0, 0.94)
	foliage.vertex_color_use_as_albedo = true
	leaves.material_override = foliage
	leaves.add_to_group("comic_toon_surfaces")
	city.add_child(leaves)
	return {"anchors": positions.size(), "clusters": leaves_multi.instance_count}
