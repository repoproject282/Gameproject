@tool
class_name RedMagicVoxelRocketCar
extends Node3D

## Reusable, mobile-friendly recreation of the red voxel rocket car from issue #4.
## The static body is batched into one mesh per material; only the four wheel
## assemblies remain separate so they can be animated by a vehicle controller later.

@export var rebuild_model: bool = false
@export_range(0.0, 1.0, 0.01) var exhaust_pulse_amount: float = 0.12
@export_range(0.1, 8.0, 0.1) var exhaust_pulse_speed: float = 2.2

const MAT_PAINT := 0
const MAT_PAINT_LIGHT := 1
const MAT_DARK := 2
const MAT_METAL := 3
const MAT_GLASS := 4
const MAT_RUBBER := 5
const MAT_GLOW := 6
const MAT_FLAME := 7
const MAT_FLAME_CORE := 8
const MATERIAL_COUNT := 9

const HALF_PI := PI * 0.5
const WHEEL_RADIUS := 0.44
const WHEEL_WIDTH := 0.34
const WHEEL_X := 1.075
const WHEEL_Z := 1.43
const FRONT_Z := -2.22

var _surface_tools: Array[SurfaceTool] = []
var _materials: Array[Material] = []
var _generated_root: Node3D
var _glow_material: StandardMaterial3D
var _flame_material: StandardMaterial3D
var _flame_core_material: StandardMaterial3D
var _elapsed := 0.0

const BOX_FACES := [
	[0, 3, 2, 1], # front (-Z)
	[4, 5, 6, 7], # rear (+Z)
	[1, 2, 6, 5], # right (+X)
	[0, 4, 7, 3], # left (-X)
	[3, 7, 6, 2], # top (+Y)
	[0, 1, 5, 4]  # bottom (-Y)
]

func _ready() -> void:
	_build_model()

func _process(delta: float) -> void:
	_elapsed += delta
	if rebuild_model:
		rebuild_model = false
		_build_model()
	var pulse := 1.0 - exhaust_pulse_amount * 0.5 + exhaust_pulse_amount * 0.5 * sin(_elapsed * exhaust_pulse_speed)
	if _glow_material != null:
		_glow_material.emission_energy_multiplier = 2.8 * pulse
	if _flame_material != null:
		_flame_material.emission_energy_multiplier = 2.1 * pulse
	if _flame_core_material != null:
		_flame_core_material.emission_energy_multiplier = 4.0 * pulse

func _build_model() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		_generated_root.free()
	_generated_root = Node3D.new()
	_generated_root.name = "RedMagicVoxelRocketCar_Generated"
	add_child(_generated_root)
	if Engine.is_editor_hint():
		_generated_root.owner = get_tree().edited_scene_root

	_create_materials()
	_surface_tools.clear()
	for material_index in range(MATERIAL_COUNT):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface_tools.append(surface)

	_build_chassis()
	_build_cabin()
	_build_wheels()
	_build_front_details()
	_build_side_details()
	_build_roof_louvres()
	_build_rear_spoiler()
	_build_rocket_exhausts()
	_commit_static_meshes()

func _create_materials() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#a80a1d")
	paint.metallic = 0.68
	paint.roughness = 0.24
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.78
	paint.clearcoat_roughness = 0.12

	var paint_light := StandardMaterial3D.new()
	paint_light.albedo_color = Color("#cf122b")
	paint_light.metallic = 0.62
	paint_light.roughness = 0.26
	paint_light.clearcoat_enabled = true
	paint_light.clearcoat = 0.65
	paint_light.clearcoat_roughness = 0.14

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#17151b")
	dark.metallic = 0.34
	dark.roughness = 0.42

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#aeb3bd")
	metal.metallic = 0.86
	metal.roughness = 0.25

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#101b2a")
	glass.metallic = 0.48
	glass.roughness = 0.22
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.8

	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("#0b0b10")
	rubber.metallic = 0.02
	rubber.roughness = 0.88

	_glow_material = _make_emission_material(Color("#ff2441"), 2.8)
	_flame_material = _make_emission_material(Color("#ff5368"), 2.1)
	_flame_core_material = _make_emission_material(Color("#ffe0e7"), 4.0)

	_materials.clear()
	_materials.append(paint)
	_materials.append(paint_light)
	_materials.append(dark)
	_materials.append(metal)
	_materials.append(glass)
	_materials.append(rubber)
	_materials.append(_glow_material)
	_materials.append(_flame_material)
	_materials.append(_flame_core_material)

func _make_emission_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material

func _box(material_index: int, center: Vector3, size: Vector3, rotation: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis(Vector3.RIGHT, rotation.x) * Basis(Vector3.UP, rotation.y) * Basis(Vector3.BACK, rotation.z)
	var half := size * 0.5
	var vertices: Array[Vector3] = [
		Vector3(-half.x, -half.y, -half.z),
		Vector3(half.x, -half.y, -half.z),
		Vector3(half.x, half.y, -half.z),
		Vector3(-half.x, half.y, -half.z),
		Vector3(-half.x, -half.y, half.z),
		Vector3(half.x, -half.y, half.z),
		Vector3(half.x, half.y, half.z),
		Vector3(-half.x, half.y, half.z)
	]
	for i in range(vertices.size()):
		vertices[i] = center + basis * vertices[i]
	var surface: SurfaceTool = _surface_tools[material_index]
	for face in BOX_FACES:
		_add_quad(surface, vertices[face[0]], vertices[face[1]], vertices[face[2]], vertices[face[3]])

func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(d)

func _build_chassis() -> void:
	# Broad, squared lower body and layered rocker panels.
	_box(MAT_DARK, Vector3(0.0, 0.61, 0.03), Vector3(1.98, 0.30, 4.20))
	_box(MAT_PAINT, Vector3(0.0, 0.82, 0.0), Vector3(2.12, 0.48, 4.28))
	_box(MAT_PAINT_LIGHT, Vector3(0.0, 1.035, -1.53), Vector3(2.02, 0.24, 1.30))
	_box(MAT_PAINT, Vector3(0.0, 1.025, 1.47), Vector3(2.02, 0.23, 0.86))
	_box(MAT_DARK, Vector3(0.0, 0.49, 0.03), Vector3(1.94, 0.12, 3.82))

	# Squared shoulders and over-fenders give the car its compact armored stance.
	for side in [-1.0, 1.0]:
		_box(MAT_PAINT, Vector3(side * 0.99, 1.035, -1.42), Vector3(0.22, 0.32, 1.18))
		_box(MAT_PAINT, Vector3(side * 0.99, 1.035, 1.36), Vector3(0.22, 0.34, 1.12))
		_box(MAT_DARK, Vector3(side * 1.075, 0.55, 0.0), Vector3(0.10, 0.18, 2.70))
		_box(MAT_PAINT_LIGHT, Vector3(side * 1.065, 0.70, -0.02), Vector3(0.07, 0.10, 2.56))

	# Stepped front fascia and layered rear diffuser.
	_box(MAT_DARK, Vector3(0.0, 0.66, FRONT_Z), Vector3(2.10, 0.32, 0.22))
	_box(MAT_PAINT, Vector3(0.0, 0.82, -2.13), Vector3(1.92, 0.25, 0.20))
	_box(MAT_DARK, Vector3(0.0, 0.60, 2.13), Vector3(2.08, 0.31, 0.24))
	_box(MAT_PAINT, Vector3(0.0, 0.86, 2.10), Vector3(1.98, 0.28, 0.22))
	for x in [-0.78, -0.40, 0.0, 0.40, 0.78]:
		_box(MAT_DARK, Vector3(x, 0.48, 2.08), Vector3(0.065, 0.34, 0.19))

	# Angular wheel-arch caps above each tyre.
	for side in [-1.0, 1.0]:
		for wheel_z in [-WHEEL_Z, WHEEL_Z]:
			for segment in range(7):
				var angle := PI * float(segment) / 6.0
				var arch_y := 0.48 + sin(angle) * 0.48
				var arch_z := wheel_z + cos(angle) * 0.48
				_box(MAT_DARK, Vector3(side * 1.105, arch_y, arch_z), Vector3(0.105, 0.14, 0.19), Vector3(angle * 0.50, 0.0, 0.0))
				if segment in [1, 3, 5]:
					_box(MAT_PAINT_LIGHT, Vector3(side * 1.165, arch_y + 0.015, arch_z), Vector3(0.045, 0.06, 0.10), Vector3(angle * 0.50, 0.0, 0.0))

func _build_cabin() -> void:
	# Dark angular glasshouse with a flat red roof, like the source model.
	_box(MAT_DARK, Vector3(0.0, 1.39, 0.02), Vector3(1.66, 0.54, 1.72))
	_box(MAT_GLASS, Vector3(0.0, 1.48, -0.10), Vector3(1.48, 0.40, 1.43))
	_box(MAT_PAINT, Vector3(0.0, 1.94, -0.10), Vector3(1.58, 0.20, 1.42))

	for side in [-1.0, 1.0]:
		_box(MAT_PAINT_LIGHT, Vector3(side * 0.84, 1.49, -0.70), Vector3(0.13, 0.52, 0.15), Vector3(0.0, 0.0, -0.10 * side))
		_box(MAT_PAINT, Vector3(side * 0.84, 1.49, 0.64), Vector3(0.13, 0.52, 0.15), Vector3(0.0, 0.0, 0.10 * side))
		_box(MAT_DARK, Vector3(side * 0.91, 1.50, -0.02), Vector3(0.055, 0.36, 0.84))
		_box(MAT_GLASS, Vector3(side * 0.944, 1.50, -0.02), Vector3(0.025, 0.29, 0.65))

	# Front and rear windscreens are dark, angular single panels.
	_box(MAT_GLASS, Vector3(0.0, 1.61, -0.82), Vector3(1.34, 0.36, 0.08), Vector3(0.36, 0.0, 0.0))
	_box(MAT_GLASS, Vector3(0.0, 1.60, 0.82), Vector3(1.30, 0.34, 0.08), Vector3(-0.34, 0.0, 0.0))
	_box(MAT_PAINT_LIGHT, Vector3(0.0, 1.91, -0.83), Vector3(1.56, 0.08, 0.14))
	_box(MAT_PAINT, Vector3(0.0, 1.91, 0.78), Vector3(1.54, 0.08, 0.16))

func _build_wheels() -> void:
	for rear in [false, true]:
		var wheel_z := WHEEL_Z if rear else -WHEEL_Z
		for side in [-1.0, 1.0]:
			var wheel := Node3D.new()
			wheel.name = ("Rear" if rear else "Front") + ("Right" if side > 0.0 else "Left") + "Wheel"
			wheel.position = Vector3(side * WHEEL_X, WHEEL_RADIUS, wheel_z)
			_generated_root.add_child(wheel)
			_set_generated_owner(wheel)
			_add_wheel_component(wheel, "LowPolyTyre", _cylinder_mesh(WHEEL_RADIUS, WHEEL_WIDTH, 14), Vector3.ZERO, -HALF_PI, _materials[MAT_RUBBER])
			for outward in [-1.0, 1.0]:
				_add_wheel_component(wheel, "SilverRim", _cylinder_mesh(0.285, 0.045, 12), Vector3(outward * 0.17, 0.0, 0.0), -HALF_PI, _materials[MAT_METAL])
				_add_wheel_component(wheel, "RedHub", _cylinder_mesh(0.115, 0.055, 10), Vector3(outward * 0.205, 0.0, 0.0), -HALF_PI, _materials[MAT_PAINT_LIGHT])
				_add_wheel_component(wheel, "HubHighlight", _cylinder_mesh(0.052, 0.06, 8), Vector3(outward * 0.24, 0.0, 0.0), -HALF_PI, _materials[MAT_FLAME_CORE])
				_add_wheel_spokes(wheel, outward)

func _cylinder_mesh(radius: float, height: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh

func _add_wheel_component(parent: Node3D, node_name: String, mesh: Mesh, position: Vector3, z_rotation: float, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation.z = z_rotation
	parent.add_child(instance)
	_set_generated_owner(instance)

func _add_wheel_spokes(parent: Node3D, outward: float) -> void:
	for spoke_index in range(6):
		var angle := TAU * float(spoke_index) / 6.0
		var spoke := MeshInstance3D.new()
		spoke.name = "SilverStarSpoke_%02d_%s" % [spoke_index, "R" if outward > 0.0 else "L"]
		var spoke_mesh := BoxMesh.new()
		spoke_mesh.size = Vector3(0.035, 0.245, 0.055)
		spoke.mesh = spoke_mesh
		spoke.material_override = _materials[MAT_METAL]
		spoke.position = Vector3(outward * 0.205, cos(angle) * 0.145, sin(angle) * 0.145)
		spoke.rotation.x = angle
		parent.add_child(spoke)
		_set_generated_owner(spoke)

func _build_front_details() -> void:
	# Broad grille, stepped splitter, and bright pixel headlamps.
	_box(MAT_DARK, Vector3(0.0, 0.80, -2.245), Vector3(0.86, 0.18, 0.055))
	_box(MAT_METAL, Vector3(0.0, 0.70, -2.272), Vector3(0.58, 0.035, 0.022))
	for side in [-1.0, 1.0]:
		_box(MAT_GLOW, Vector3(side * 0.77, 0.92, -2.255), Vector3(0.32, 0.09, 0.06))
		_box(MAT_FLAME_CORE, Vector3(side * 0.83, 0.92, -2.29), Vector3(0.12, 0.035, 0.025))
		_box(MAT_DARK, Vector3(side * 0.96, 0.66, -2.18), Vector3(0.18, 0.25, 0.12))
	_box(MAT_PAINT_LIGHT, Vector3(0.0, 0.52, -2.23), Vector3(2.12, 0.10, 0.20))

	# Two recessed bonnet vents and individual transverse louvers.
	for side in [-1.0, 1.0]:
		_box(MAT_DARK, Vector3(side * 0.46, 1.17, -1.48), Vector3(0.28, 0.028, 0.78))
		for vent_index in range(5):
			_box(MAT_METAL, Vector3(side * 0.46, 1.195, -1.80 + float(vent_index) * 0.15), Vector3(0.22, 0.035, 0.045))
	_box(MAT_PAINT_LIGHT, Vector3(0.0, 1.17, -2.10), Vector3(1.62, 0.07, 0.10))

func _build_side_details() -> void:
	for side in [-1.0, 1.0]:
		# Recessed door and raised red frame.
		_box(MAT_DARK, Vector3(side * 1.087, 0.93, -0.05), Vector3(0.045, 0.58, 1.32))
		_box(MAT_PAINT, Vector3(side * 1.115, 0.93, -0.05), Vector3(0.035, 0.49, 1.22))
		_box(MAT_DARK, Vector3(side * 1.14, 1.20, -0.05), Vector3(0.035, 0.035, 1.20))
		_box(MAT_METAL, Vector3(side * 1.145, 1.18, -0.55), Vector3(0.035, 0.045, 0.18))

		# Signature glowing diamond door emblem with a pale inner core.
		_box(MAT_DARK, Vector3(side * 1.155, 0.95, -0.04), Vector3(0.06, 0.40, 0.40), Vector3(PI * 0.25, 0.0, 0.0))
		_box(MAT_GLOW, Vector3(side * 1.19, 0.95, -0.04), Vector3(0.045, 0.32, 0.32), Vector3(PI * 0.25, 0.0, 0.0))
		_box(MAT_FLAME_CORE, Vector3(side * 1.218, 0.95, -0.04), Vector3(0.025, 0.13, 0.13), Vector3(PI * 0.25, 0.0, 0.0))

		# Block-built red energy pixels around the rear quarter panel.
		for pixel in range(6):
			var px := side * (1.15 + (0.035 if pixel % 2 == 0 else 0.0))
			var py := 0.80 + float(pixel) * 0.075
			var pz := 0.70 + float(pixel) * 0.11
			_box(MAT_PAINT_LIGHT if pixel % 2 == 0 else MAT_GLOW, Vector3(px, py, pz), Vector3(0.055, 0.075, 0.075))
		for pixel in range(4):
			_box(MAT_GLOW, Vector3(side * 1.17, 0.76 + float(pixel) * 0.10, -1.08 - float(pixel) * 0.08), Vector3(0.035, 0.055, 0.06))

		# Angular side mirror and lower glowing rocker strips.
		_box(MAT_DARK, Vector3(side * 1.05, 1.40, -0.82), Vector3(0.20, 0.12, 0.18))
		_box(MAT_PAINT_LIGHT, Vector3(side * 1.16, 1.42, -0.82), Vector3(0.06, 0.10, 0.12))
		_box(MAT_GLOW, Vector3(side * 1.17, 0.61, 0.02), Vector3(0.035, 0.035, 1.55))

func _build_roof_louvres() -> void:
	# Red flat roof plate with subtle inset panel divisions.
	_box(MAT_PAINT_LIGHT, Vector3(0.0, 2.052, -0.34), Vector3(1.42, 0.035, 0.68))
	for line_index in range(4):
		_box(MAT_PAINT, Vector3(-0.50 + float(line_index) * 0.33, 2.074, -0.34), Vector3(0.018, 0.012, 0.58))

	# Six silver-grey louvres descend toward the rear deck.
	_box(MAT_DARK, Vector3(0.0, 1.82, 0.72), Vector3(1.48, 0.10, 0.86), Vector3(-0.22, 0.0, 0.0))
	for slat in range(7):
		var z := 0.37 + float(slat) * 0.12
		var y := 1.86 - float(slat) * 0.025
		_box(MAT_METAL, Vector3(0.0, y, z), Vector3(1.43, 0.065, 0.075), Vector3(-0.22, 0.0, 0.0))
		_box(MAT_DARK, Vector3(0.0, y - 0.043, z + 0.037), Vector3(1.40, 0.018, 0.025), Vector3(-0.22, 0.0, 0.0))

func _build_rear_spoiler() -> void:
	for side in [-1.0, 1.0]:
		_box(MAT_DARK, Vector3(side * 0.74, 1.60, 1.79), Vector3(0.16, 0.56, 0.20), Vector3(-0.12, 0.0, -0.10 * side))
		_box(MAT_PAINT_LIGHT, Vector3(side * 0.77, 1.91, 1.83), Vector3(0.38, 0.18, 0.48))
		_box(MAT_GLOW, Vector3(side * 0.77, 2.01, 1.83), Vector3(0.31, 0.025, 0.35))
	_box(MAT_PAINT, Vector3(0.0, 1.83, 1.91), Vector3(1.98, 0.16, 0.34))
	_box(MAT_DARK, Vector3(0.0, 1.73, 1.92), Vector3(2.02, 0.045, 0.36))
	_box(MAT_GLOW, Vector3(0.0, 1.92, 1.92), Vector3(1.72, 0.025, 0.22))

func _build_rocket_exhausts() -> void:
	for side in [-1.0, 1.0]:
		var x := side * 0.54
		_box(MAT_DARK, Vector3(x, 0.83, 2.22), Vector3(0.38, 0.30, 0.30))
		_box(MAT_METAL, Vector3(x, 0.83, 2.38), Vector3(0.29, 0.23, 0.14))
		_box(MAT_GLOW, Vector3(x, 0.83, 2.47), Vector3(0.23, 0.18, 0.08))

		# Layered, stepped flame segments reproduce the blocky twin jet plumes.
		_box(MAT_FLAME, Vector3(x, 0.83, 2.67), Vector3(0.28, 0.20, 0.34))
		_box(MAT_FLAME, Vector3(x, 0.83, 2.91), Vector3(0.23, 0.16, 0.27))
		_box(MAT_FLAME_CORE, Vector3(x, 0.83, 3.08), Vector3(0.15, 0.11, 0.27))
		_box(MAT_FLAME_CORE, Vector3(x, 0.83, 3.25), Vector3(0.095, 0.07, 0.16))
		for shard in range(3):
			var shard_side := -1.0 if shard == 0 else (1.0 if shard == 1 else 0.0)
			_box(MAT_FLAME, Vector3(x + shard_side * 0.11, 0.83 + (0.045 if shard == 2 else 0.0), 2.78 + float(shard) * 0.13), Vector3(0.07, 0.10, 0.28), Vector3(0.0, 0.0, shard_side * 0.18))
		_box(MAT_FLAME_CORE, Vector3(x, 0.83, 3.37), Vector3(0.055, 0.045, 0.11))

func _commit_static_meshes() -> void:
	var names := ["Paint", "BrightRed", "Obsidian", "SilverMetal", "TintedGlass", "Rubber", "RedGlow", "Flame", "FlameCore"]
	for material_index in range(MATERIAL_COUNT):
		_surface_tools[material_index].generate_normals()
		var mesh := _surface_tools[material_index].commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[material_index])
		var instance := MeshInstance3D.new()
		instance.name = "CarMesh_" + names[material_index]
		instance.mesh = mesh
		_generated_root.add_child(instance)
		_set_generated_owner(instance)

func _set_generated_owner(node: Node) -> void:
	if Engine.is_editor_hint() and get_tree() != null and get_tree().edited_scene_root != null:
		node.owner = get_tree().edited_scene_root
