extends Node3D

@export var auto_rotate_on_start := false
@export_range(0.0, 0.8, 0.01) var turntable_speed := 0.12
@export_range(0.1, 2.0, 0.05) var boost_duration := 0.95
@export_range(8, 48, 1) var exhaust_particle_count := 24
@export var show_touch_controls := true

const TRACK_X := 1.0
const WHEEL_BASE := 1.38
const WHEEL_RADIUS := 0.44

@onready var _turntable: Node3D = $Turntable
@onready var _car: Node3D = $Turntable/Car

var _m: Dictionary = {}
var _wheels: Array[Node3D] = []
var _exhaust: Array[GPUParticles3D] = []
var _sparks: Array[GPUParticles3D] = []
var _flames: Array[MeshInstance3D] = []
var _pivot: Node3D
var _camera: Camera3D
var _status: Label
var _rotate_button: Button
var _rotating := false
var _boost_time := 0.0
var _distance := 7.9
var _dragging := false

func _ready() -> void:
	_rotating = auto_rotate_on_start
	_make_materials()
	_build_cockpit()
	_build_wheels()
	_build_suspension()
	_build_showroom()
	_build_camera()
	_build_fx()
	if show_touch_controls:
		_build_hud()
	_validate()
	set_process(true)

func _process(delta: float) -> void:
	if _rotating:
		_turntable.rotate_y(delta * turntable_speed)
	var spin := 0.55 if _rotating else 0.0
	if _boost_time > 0.0:
		_boost_time = maxf(0.0, _boost_time - delta)
		spin = 13.0
	for p in _exhaust:
		p.emitting = _boost_time > 0.0
	for p in _sparks:
		p.emitting = _boost_time > 0.0
	for f in _flames:
		f.visible = _boost_time > 0.0
	for wheel in _wheels:
		wheel.rotate_x(delta * spin)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_orbit(event.relative)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(-0.45)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(0.45)
	elif event is InputEventMouseMotion and _dragging:
		_orbit(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			_boost()
		elif event.keycode == KEY_R:
			_toggle_rotate()

func _orbit(delta: Vector2) -> void:
	_pivot.rotate_y(-delta.x * 0.006)
	_pivot.rotation.x = clampf(_pivot.rotation.x - delta.y * 0.004, -0.25, 0.42)

func _mat(color: Color, metallic: float, roughness: float, clearcoat: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if clearcoat > 0.0:
		material.clearcoat_enabled = true
		material.clearcoat = clearcoat
		material.clearcoat_roughness = 0.08
	return material

func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material

func _make_materials() -> void:
	_m["paint"] = _mat(Color("#8f0717"), 0.78, 0.19, 0.82)
	_m["ceramic"] = _mat(Color("#090b12"), 0.62, 0.22, 0.66)
	_m["carbon"] = _mat(Color("#11141b"), 0.34, 0.38)
	_m["titanium"] = _mat(Color("#737d8b"), 0.92, 0.23)
	_m["gold"] = _mat(Color("#b88945"), 0.88, 0.20)
	_m["brake"] = _mat(Color("#343b47"), 0.74, 0.34)
	_m["rubber"] = _mat(Color("#101014"), 0.02, 0.82)
	_m["glass"] = _mat(Color("#081723"), 0.68, 0.10, 1.0)
	_m["red"] = _emissive(Color("#ff294d"), 3.0)
	_m["amber"] = _emissive(Color("#ff8b42"), 2.0)

func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	node.rotation = rot
	parent.add_child(node)
	return node

func _cylinder(parent: Node3D, node_name: String, radius: float, depth: float, material: Material, pos: Vector3, axis_x := true) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = 28
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	if axis_x:
		node.rotation.z = PI * 0.5
	else:
		node.rotation.x = PI * 0.5
	parent.add_child(node)
	return node

func _torus(parent: Node3D, node_name: String, inner: float, outer: float, material: Material, pos: Vector3, axis_x := false) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 32
	mesh.ring_segments = 8
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	if axis_x:
		node.rotation.z = PI * 0.5
	parent.add_child(node)
	return node

func _multi(parent: Node3D, node_name: String, mesh: Mesh, transforms: Array[Transform3D], material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	parent.add_child(node)
	return node

func _rod(parent: Node3D, node_name: String, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var direction := b - a
	if direction.length_squared() < 0.00001:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	mesh.radial_segments = 10
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.transform = Transform3D(Basis(Vector3.UP, direction.normalized()), (a + b) * 0.5)
	parent.add_child(node)

func _build_cockpit() -> void:
	var canopy := SphereMesh.new()
	canopy.radius = 1.0
	canopy.height = 1.15
	canopy.radial_segments = 32
	canopy.rings = 16
	var glass := MeshInstance3D.new()
	glass.name = "RM_Tinted_Canopy"
	glass.mesh = canopy
	glass.material_override = _m["glass"]
	glass.scale = Vector3(0.55, 0.255, 0.82)
	glass.position = Vector3(0.0, 1.285, -0.18)
	_car.add_child(glass)
	_box(_car, "RM_Canopy_Roof_Bridge", Vector3(0.92, 0.055, 0.16), Vector3(0.0, 1.49, -0.17), _m["carbon"])
	for side in [-1.0, 1.0]:
		_box(_car, "RM_Canopy_Side_Rail", Vector3(0.045, 0.055, 0.96), Vector3(side * 0.48, 1.37, -0.16), _m["titanium"])
		_box(_car, "RM_A_Pillar", Vector3(0.055, 0.30, 0.055), Vector3(side * 0.43, 1.34, -0.72), _m["carbon"], Vector3(-0.35, 0.0, side * 0.12))
		_box(_car, "RM_C_Pillar", Vector3(0.055, 0.27, 0.055), Vector3(side * 0.43, 1.34, 0.39), _m["carbon"], Vector3(0.30, 0.0, side * 0.12))
	var lamp := _box(_car, "RM_Front_LED_Blade", Vector3(0.66, 0.025, 0.035), Vector3(0.0, 0.50, -2.20), _m["red"])
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(_car, "RM_Rear_Light_Bar", Vector3(1.10, 0.035, 0.025), Vector3(0.0, 0.78, 2.19), _m["red"])
	for side in [-1.0, 1.0]:
		_box(_car, "RM_Front_Light_Pod", Vector3(0.22, 0.035, 0.045), Vector3(side * 0.72, 0.46, -2.05), _m["amber"])
		_box(_car, "RM_Exhaust_Bezel", Vector3(0.31, 0.21, 0.075), Vector3(side * 0.48, 0.37, 2.22), _m["carbon"])
		_cylinder(_car, "RM_Exhaust_Titanium_Tube", 0.085, 0.11, _m["titanium"], Vector3(side * 0.48, 0.38, 2.26), false)

func _build_wheels() -> void:
	for axle in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			var center := Vector3(side * TRACK_X, WHEEL_RADIUS, -axle * WHEEL_BASE)
			var wheel := Node3D.new()
			wheel.name = "RM_Spinning_Rim"
			wheel.position = center
			_turntable.add_child(wheel)
			_wheels.append(wheel)
			_cylinder(wheel, "RM_Performance_Tyre", WHEEL_RADIUS, 0.34, _m["rubber"], Vector3.ZERO)
			_cylinder(wheel, "RM_Vented_Brake_Rotor", 0.238, 0.026, _m["brake"], Vector3(side * 0.112, 0.0, 0.0))
			_cylinder(wheel, "RM_Rotor_Hat", 0.112, 0.048, _m["titanium"], Vector3(side * 0.135, 0.0, 0.0))
			_torus(wheel, "RM_Forged_Rim_Lip", 0.264, 0.302, _m["titanium"], Vector3(side * 0.174, 0.0, 0.0), true)
			_cylinder(wheel, "RM_Centre_Lock_Hub", 0.092, 0.048, _m["gold"], Vector3(side * 0.187, 0.0, 0.0))
			var spoke_mesh := BoxMesh.new()
			spoke_mesh.size = Vector3(0.036, 0.235, 0.048)
			var spokes: Array[Transform3D] = []
			for i in 5:
				var angle := TAU * float(i) / 5.0
				spokes.append(Transform3D(Basis(Vector3.RIGHT, angle), Vector3(side * 0.18, cos(angle) * 0.155, sin(angle) * 0.155)))
			_multi(wheel, "RM_Five_Spoke_Assembly", spoke_mesh, spokes, _m["titanium"])
			var lug_mesh := SphereMesh.new()
			lug_mesh.radius = 0.018
			lug_mesh.height = 0.036
			lug_mesh.radial_segments = 8
			lug_mesh.rings = 4
			var lugs: Array[Transform3D] = []
			for i in 5:
				var angle := TAU * float(i) / 5.0 + 0.25
				lugs.append(Transform3D(Basis.IDENTITY, Vector3(side * 0.218, cos(angle) * 0.075, sin(angle) * 0.075)))
			_multi(wheel, "RM_Centre_Lock_Fasteners", lug_mesh, lugs, _m["gold"])
			var vents: Array[Transform3D] = []
			for i in 10:
				var angle := TAU * float(i) / 10.0
				vents.append(Transform3D(Basis.IDENTITY, Vector3(side * 0.126, cos(angle) * 0.192, sin(angle) * 0.192)))
			var vent_mesh := SphereMesh.new()
			vent_mesh.radius = 0.012
			vent_mesh.height = 0.024
			vent_mesh.radial_segments = 6
			vent_mesh.rings = 3
			_multi(wheel, "RM_Rotor_Vent_Ports", vent_mesh, vents, _m["ceramic"])
			_box(_turntable, "RM_Monoblock_Caliper", Vector3(0.105, 0.18, 0.29), center + Vector3(side * 0.11, 0.12, 0.035), _m["paint"])
			_box(_turntable, "RM_Caliper_Bridge", Vector3(0.12, 0.035, 0.09), center + Vector3(side * 0.11, 0.12, -0.16), _m["gold"])

func _build_suspension() -> void:
	for axle in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			var wheel := Vector3(side * TRACK_X, WHEEL_RADIUS, -axle * WHEEL_BASE)
			var upper_inner := Vector3(side * 0.48, 0.69, wheel.z + axle * 0.22)
			var upper_outer := wheel + Vector3(-side * 0.10, 0.12, axle * 0.04)
			var lower_inner := Vector3(side * 0.48, 0.22, wheel.z + axle * 0.22)
			var lower_outer := wheel + Vector3(-side * 0.10, -0.16, axle * 0.02)
			_rod(_turntable, "RM_Upper_Control_Arm", upper_inner, upper_outer, 0.025, _m["titanium"])
			_rod(_turntable, "RM_Lower_Control_Arm", lower_inner, lower_outer, 0.031, _m["carbon"])
			_rod(_turntable, "RM_Damper_Core", lower_inner + Vector3(side * 0.03, 0.08, 0.0), upper_outer, 0.034, _m["gold"])
			_box(_turntable, "RM_Suspension_Pivot", Vector3(0.08, 0.085, 0.085), upper_inner, _m["titanium"])
			_box(_turntable, "RM_Lower_Ball_Joint", Vector3(0.075, 0.075, 0.075), lower_outer, _m["gold"])

func _build_showroom() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070910")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9baacb")
	env.ambient_light_energy = 0.72
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.38
	env.glow_bloom = 0.045
	env.glow_hdr_threshold = 1.25
	env.fog_enabled = true
	env.fog_light_color = Color("#202b46")
	env.fog_light_energy = 0.42
	env.fog_density = 0.006
	env.fog_depth_begin = 8.0
	env.fog_depth_end = 32.0
	var world := WorldEnvironment.new()
	world.name = "RM_Showroom_World"
	world.environment = env
	add_child(world)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(32.0, 32.0)
	var floor_mat := _mat(Color("#07090f"), 0.58, 0.24)
	var floor := MeshInstance3D.new()
	floor.name = "RM_Obsidian_Showroom_Floor"
	floor.mesh = floor_mesh
	floor.material_override = floor_mat
	floor.position.y = -0.085
	add_child(floor)

	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 3.32
	plinth_mesh.bottom_radius = 3.32
	plinth_mesh.height = 0.10
	plinth_mesh.radial_segments = 80
	var plinth := MeshInstance3D.new()
	plinth.name = "RM_Machined_Showcase_Plinth"
	plinth.mesh = plinth_mesh
	plinth.material_override = _mat(Color("#171b25"), 0.72, 0.22)
	plinth.position.y = -0.055
	add_child(plinth)
	_torus(self, "RM_Outer_Plinth_Energy_Ring", 3.255, 3.292, _m["red"], Vector3.ZERO)
	_torus(self, "RM_Inner_Plinth_Machined_Ring", 3.08, 3.095, _m["gold"], Vector3(0.0, 0.004, 0.0))

	var halo := TorusMesh.new()
	halo.inner_radius = 2.42
	halo.outer_radius = 2.48
	halo.rings = 72
	halo.ring_segments = 8
	var halo_node := MeshInstance3D.new()
	halo_node.name = "RM_Backdrop_Mechanical_Halo"
	halo_node.mesh = halo
	halo_node.material_override = _m["titanium"]
	halo_node.position = Vector3(0.0, 2.35, -1.7)
	halo_node.scale = Vector3(1.35, 1.0, 0.86)
	add_child(halo_node)

	for side in [-1.0, 1.0]:
		_box(self, "RM_Showroom_Light_Pylon", Vector3(0.10, 3.8, 0.10), Vector3(side * 5.2, 1.85, -1.7), _m["ceramic"])
		_box(self, "RM_Showroom_Pylon_Light", Vector3(0.026, 3.1, 0.035), Vector3(side * 5.12, 1.85, -1.7), _m["red"])

	var key := DirectionalLight3D.new()
	key.name = "RM_Cinematic_Key"
	key.light_color = Color("#e4eaff")
	key.light_energy = 1.85
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 18.0
	key.rotation_degrees = Vector3(-43.0, -34.0, 0.0)
	add_child(key)

	_add_omni_light("RM_Red_Rim_Light", Color("#ff2148"), 1.8, 8.5, Vector3(-3.7, 2.3, 2.7))
	_add_omni_light("RM_Cool_Fill_Light", Color("#547dff"), 1.55, 9.0, Vector3(3.8, 2.6, -2.5))
	_add_omni_light("RM_Overhead_Softbox", Color("#ffd5c4"), 2.1, 7.0, Vector3(0.0, 4.5, 0.5))

	var probe := ReflectionProbe.new()
	probe.name = "RM_Showroom_Reflection_Probe"
	probe.size = Vector3(14.0, 7.0, 14.0)
	probe.max_distance = 16.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.position = Vector3(0.0, 1.8, 0.0)
	add_child(probe)

func _add_omni_light(node_name: String, color: Color, energy: float, reach: float, pos: Vector3) -> void:
	var light := OmniLight3D.new()
	light.name = node_name
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = pos
	add_child(light)

func _build_camera() -> void:
	_pivot = Node3D.new()
	_pivot.name = "RM_Showcase_Camera_Pivot"
	_pivot.position = Vector3(0.0, 0.88, 0.0)
	add_child(_pivot)
	_camera = Camera3D.new()
	_camera.name = "RM_Showcase_Camera"
	_camera.fov = 39.0
	_camera.near = 0.08
	_camera.far = 60.0
	_pivot.add_child(_camera)
	_reset_camera()

func _reset_camera() -> void:
	_pivot.rotation = Vector3(0.10, 0.50, 0.0)
	_distance = 7.9
	_camera.position = Vector3(3.55, 2.05, _distance)
	_camera.look_at(_pivot.global_position, Vector3.UP)
	_camera.make_current()

func _zoom(amount: float) -> void:
	_distance = clampf(_distance + amount, 5.2, 10.5)
	_camera.position = Vector3(3.55, 2.05, _distance) * (_distance / 7.9)
	_camera.look_at(_pivot.global_position, Vector3.UP)

func _build_fx() -> void:
	var exhaust_quad := QuadMesh.new()
	exhaust_quad.size = Vector2(0.10, 0.10)
	var fire_mat := StandardMaterial3D.new()
	fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire_mat.albedo_color = Color(1.0, 0.22, 0.055, 0.82)
	fire_mat.emission_enabled = true
	fire_mat.emission = Color("#ff4a16")
	fire_mat.emission_energy_multiplier = 2.6
	exhaust_quad.material = fire_mat

	var fire_process := ParticleProcessMaterial.new()
	fire_process.direction = Vector3(0.0, 0.0, 1.0)
	fire_process.spread = 11.0
	fire_process.initial_velocity_min = 1.8
	fire_process.initial_velocity_max = 3.8
	fire_process.gravity = Vector3.ZERO
	fire_process.damping_min = 0.35
	fire_process.damping_max = 0.8
	fire_process.scale_min = 0.055
	fire_process.scale_max = 0.15
	fire_process.color = Color("#ff5a24")

	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2(0.035, 0.035)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.albedo_color = Color(1.0, 0.68, 0.22, 0.95)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color("#ffb44b")
	spark_mat.emission_energy_multiplier = 3.0
	spark_quad.material = spark_mat

	var spark_process := ParticleProcessMaterial.new()
	spark_process.direction = Vector3(0.0, 0.08, 1.0)
	spark_process.spread = 36.0
	spark_process.initial_velocity_min = 2.6
	spark_process.initial_velocity_max = 5.2
	spark_process.gravity = Vector3(0.0, -2.2, 0.0)
	spark_process.scale_min = 0.018
	spark_process.scale_max = 0.045
	spark_process.color = Color("#ffca76")

	for side in [-1.0, 1.0]:
		var particles := GPUParticles3D.new()
		particles.name = "RM_Exhaust_Particles"
		particles.amount = exhaust_particle_count
		particles.lifetime = 0.55
		particles.emitting = false
		particles.local_coords = true
		particles.process_material = fire_process.duplicate()
		particles.draw_pass_1 = exhaust_quad
		particles.position = Vector3(side * 0.48, 0.42, 2.30)
		_turntable.add_child(particles)
		_exhaust.append(particles)

		var sparks := GPUParticles3D.new()
		sparks.name = "RM_Exhaust_Sparks"
		sparks.amount = maxi(8, int(exhaust_particle_count / 2))
		sparks.lifetime = 0.28
		sparks.emitting = false
		sparks.local_coords = true
		sparks.process_material = spark_process.duplicate()
		sparks.draw_pass_1 = spark_quad
		sparks.position = Vector3(side * 0.48, 0.42, 2.29)
		_turntable.add_child(sparks)
		_sparks.append(sparks)

		var flame_mesh := CylinderMesh.new()
		flame_mesh.top_radius = 0.018
		flame_mesh.bottom_radius = 0.095
		flame_mesh.height = 0.42
		flame_mesh.radial_segments = 12
		var flame := MeshInstance3D.new()
		flame.name = "RM_Exhaust_Core_Flame"
		flame.mesh = flame_mesh
		flame.material_override = _m["amber"]
		flame.rotation.x = PI * 0.5
		flame.position = Vector3(side * 0.48, 0.42, 2.45)
		flame.visible = false
		_turntable.add_child(flame)
		_flames.append(flame)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "RM_Test_Controls"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18.0, 18.0)
	panel.custom_minimum_size = Vector2(228.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.06, 0.90)
	style.border_color = Color(0.34, 0.10, 0.18, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	var title := Label.new()
	title.text = "RED MAGIC  //  SOLARIS SPEC"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color("#f5d9dc"))
	column.add_child(title)
	_status = Label.new()
	_status.text = "SHOWCASE READY"
	_status.add_theme_font_size_override("font_size", 10)
	_status.add_theme_color_override("font_color", Color("#91a4ca"))
	column.add_child(_status)
	_rotate_button = _button("AUTO ROTATE: OFF", _toggle_rotate)
	column.add_child(_rotate_button)
	column.add_child(_button("BOOST / EXHAUST", _boost))
	column.add_child(_button("RESET CAMERA", _reset_camera))
	var zoom_row := HBoxContainer.new()
	zoom_row.add_child(_button("ZOOM +", func(): _zoom(-0.65)))
	zoom_row.add_child(_button("ZOOM −", func(): _zoom(0.65)))
	column.add_child(zoom_row)

func _button(caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(196.0, 39.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color("#edf2ff"))
	button.pressed.connect(callback)
	return button

func _toggle_rotate() -> void:
	_rotating = not _rotating
	if _rotate_button != null:
		_rotate_button.text = "AUTO ROTATE: ON" if _rotating else "AUTO ROTATE: OFF"
	if _status != null:
		_status.text = "TURNTABLE ACTIVE" if _rotating else "SHOWCASE READY"

func _boost() -> void:
	_boost_time = boost_duration
	for p in _exhaust:
		p.restart()
		p.emitting = true
	for p in _sparks:
		p.restart()
		p.emitting = true
	for f in _flames:
		f.visible = true
	if _status:
		_status.text = "ENERGY DISCHARGE // BOOST"

func _validate() -> void:
	assert(_car != null, "Red Magic car node is missing.")
	assert(_wheels.size() == 4, "Expected four wheel assemblies.")
	assert(_exhaust.size() == 2 and _sparks.size() == 2, "Expected paired exhaust and spark systems.")
	print("RED_MAGIC_SHOWCASE_READY=PASS|WHEELS=4|EXHAUST=2|SPARKS=2|RENDERER=MOBILE")
