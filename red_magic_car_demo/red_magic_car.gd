@tool
class_name RedMagicCar
extends Node3D

@export var rebuild_car: bool = false
@export var create_preview_rig: bool = true
@export var random_seed: int = 42

@export_group("Proportions")
@export var car_length: float = 4.60
@export var car_width: float = 2.10
@export var wheel_radius: float = 0.44
@export var wheel_width: float = 0.34
@export_range(8, 24, 1) var wheel_sides: int = 12
@export var wheel_base_y: float = 1.38
@export var track_x: float = 1.00

@export_group("Base Material")
@export var crimson_color: Color = Color("#960712")
@export var obsidian_color: Color = Color("#0B0B10")
@export_range(0.0, 1.0) var paint_metallic: float = 0.55
@export_range(0.0, 1.0) var paint_roughness: float = 0.22
@export_range(0.0, 1.0) var trim_metallic: float = 0.30
@export_range(0.0, 1.0) var trim_roughness: float = 0.16
@export_range(0.0, 1.0) var coat_weight: float = 0.70
@export_range(0.0, 1.0) var coat_roughness: float = 0.08
@export var facet_variation_scale: float = 18.0

@export_group("Emission Material")
@export var emission_color: Color = Color("#ff2244")
@export var emission_core_color: Color = Color("#ff6677")
@export var emission_strength: float = 10.0
@export var emission_strength_tweak: float = 1.5
@export var pulse_period: float = 2.0
@export_range(0.0, 1.0) var pulse_minimum: float = 0.15

@export_group("Exhaust Burst")
@export var flame_length: float = 1.15
@export var burst_crystal_count: int = 22
@export var burst_spread_x: float = 0.92
@export var burst_spread_z: float = 0.42

const MAT_PAINT := 0
const MAT_OBSIDIAN := 1
const MAT_EMIT := 2
const MAT_RUBBER := 3

var _materials: Array[Material] = []
var _tools: Array[SurfaceTool] = []
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _generated_root: Node3D
var _emit_material: ShaderMaterial

const BODY_RINGS := [
	[-2.30, 0.72, 0.92, 0.96, 0.80, 0.26, 0.40, 0.82, 0.92],
	[-1.96, 0.82, 0.98, 1.02, 0.84, 0.24, 0.42, 0.88, 0.98],
	[-1.28, 0.82, 0.96, 0.98, 0.78, 0.24, 0.42, 0.86, 1.00],
	[-0.62, 0.82, 0.94, 0.96, 0.66, 0.24, 0.40, 0.82, 1.24],
	[0.22, 0.82, 0.94, 0.96, 0.64, 0.24, 0.40, 0.80, 1.26],
	[0.90, 0.82, 0.96, 0.98, 0.78, 0.24, 0.40, 0.78, 0.88],
	[1.72, 0.80, 0.95, 0.96, 0.76, 0.24, 0.38, 0.68, 0.76],
	[2.16, 0.76, 0.90, 0.92, 0.72, 0.25, 0.36, 0.58, 0.64],
	[2.30, 0.70, 0.86, 0.88, 0.68, 0.26, 0.36, 0.52, 0.56]
]

const BURST_SPIKES := [
	[-0.88, 0.56, 0.09, -0.22, 0.28],
	[-0.56, 0.44, 0.075, -0.14, 0.22],
	[-0.26, 0.64, 0.095, -0.06, 0.34],
	[0.00, 0.76, 0.11, 0.00, 0.42],
	[0.26, 0.64, 0.095, 0.06, 0.34],
	[0.56, 0.44, 0.075, 0.14, 0.22],
	[0.88, 0.56, 0.09, 0.22, 0.28]
]

func _ready() -> void:
	_rebuild()

func _process(delta: float) -> void:
	_time += delta
	if rebuild_car:
		rebuild_car = false
		_rebuild()
	if _emit_material != null:
		var wave := pulse_minimum + (1.0 - pulse_minimum) * (0.5 + 0.5 * sin(_time * TAU / maxf(pulse_period, 0.01)))
		_emit_material.set_shader_parameter("emission_strength", emission_strength * emission_strength_tweak * wave)

func b2g(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y)

func euler_xyz(rot_e: Vector3) -> Basis:
	var bx := Basis(Vector3(1, 0, 0), rot_e.x)
	var by := Basis(Vector3(0, 1, 0), rot_e.y)
	var bz := Basis(Vector3(0, 0, 1), rot_e.z)
	return bz * by * bx

func rot_from_z_to(direction: Vector3) -> Basis:
	if direction.length_squared() < 0.000001:
		return Basis.IDENTITY
	return Basis(Vector3(0, 0, 1), direction.normalized())

func _rebuild() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		_generated_root.queue_free()
	_generated_root = Node3D.new()
	_generated_root.name = "RedMagic_Generated"
	add_child(_generated_root)
	_rng.seed = random_seed
	_time = 0.0
	_create_materials()
	_tools.clear()
	for i in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools.append(st)
	_build_chassis()
	_build_bodywork_details()
	_build_spoiler()
	_build_wheels()
	_commit_meshes()
	if create_preview_rig:
		_build_preview_rig()

func _create_materials() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color.WHITE
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = paint_metallic
	paint.roughness = paint_roughness
	paint.clearcoat_enabled = true
	paint.clearcoat = coat_weight
	paint.clearcoat_roughness = coat_roughness
	paint.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	paint.metallic_specular = 0.65

	var trim := StandardMaterial3D.new()
	trim.albedo_color = obsidian_color
	trim.metallic = trim_metallic
	trim.roughness = trim_roughness
	trim.clearcoat_enabled = true
	trim.clearcoat = coat_weight
	trim.clearcoat_roughness = coat_roughness
	trim.metallic_specular = 0.65

	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("#101014")
	rubber.metallic = 0.02
	rubber.roughness = 0.82

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 color_a : source_color = vec4(1.0, 0.13, 0.27, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.40, 0.47, 1.0);
uniform float noise_scale = 7.5;
uniform float emission_strength = 10.0;

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash3(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash3(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash3(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash3(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash3(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash3(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash3(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash3(i + vec3(1.0, 1.0, 1.0));
	float x00 = mix(n000, n100, f.x);
	float x10 = mix(n010, n110, f.x);
	float x01 = mix(n001, n101, f.x);
	float x11 = mix(n011, n111, f.x);
	return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}
varying vec3 local_position;
void vertex() {
	local_position = VERTEX;
}
void fragment() {
	float n = value_noise(local_position * noise_scale);
	vec3 col = mix(color_a.rgb, color_b.rgb, smoothstep(0.28, 0.82, n));
	ALBEDO = col;
	ROUGHNESS = 0.12;
	METALLIC = 0.05;
	EMISSION = col * emission_strength;
}
"""
	_emit_material = ShaderMaterial.new()
	_emit_material.shader = shader
	_emit_material.set_shader_parameter("color_a", emission_color)
	_emit_material.set_shader_parameter("color_b", emission_core_color)
	_emit_material.set_shader_parameter("noise_scale", 7.5)
	_emit_material.set_shader_parameter("emission_strength", emission_strength * emission_strength_tweak)
	_materials.clear()
	_materials.append(paint)
	_materials.append(trim)
	_materials.append(_emit_material)
	_materials.append(rubber)

func _paint_face_color(center_b: Vector3) -> Color:
	var c := crimson_color
	var sample_center := center_b * (facet_variation_scale / 18.0)
	var h := absf(sin(sample_center.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453)
	var f := (h - floorf(h)) * 0.65
	var dark := Color(c.r * 0.68, c.g * 0.68, c.b * 0.72, 1.0)
	return c.lerp(dark, f)

func _add_face_b(mat_id: int, a_b: Vector3, b_b: Vector3, c_b: Vector3, center_b: Vector3) -> void:
	var a := b2g(a_b)
	var b := b2g(b_b)
	var c := b2g(c_b)
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	var outward := b2g((a_b + b_b + c_b) / 3.0 - center_b).normalized()
	if n.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
		n = (c - a).cross(b - a).normalized()
	var color := _paint_face_color(center_b) if mat_id == MAT_PAINT else Color.WHITE
	var st: SurfaceTool = _tools[mat_id]
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(c)

func _add_quad_b(mat_id: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, center: Vector3) -> void:
	_add_face_b(mat_id, a, b, c, center)
	_add_face_b(mat_id, a, c, d, center)

func add_box_b(center: Vector3, size: Vector3, rot_e: Vector3 = Vector3.ZERO, taper_top: Vector2 = Vector2.ONE, mat: int = MAT_PAINT) -> void:
	var basis := euler_xyz(rot_e)
	var pts: Array[Vector3] = []
	for z in [-0.5, 0.5]:
		for y in [-0.5, 0.5]:
			for x in [-0.5, 0.5]:
				var p := Vector3(x, y, z) * size
				if z > 0.0:
					p.x *= taper_top.x
					p.y *= taper_top.y
				pts.append(center + basis * p)
	# index helper: z layer * 4 + y layer * 2 + x layer
	var p000: Vector3 = pts[0]
	var p100: Vector3 = pts[1]
	var p010: Vector3 = pts[2]
	var p110: Vector3 = pts[3]
	var p001: Vector3 = pts[4]
	var p101: Vector3 = pts[5]
	var p011: Vector3 = pts[6]
	var p111: Vector3 = pts[7]
	_add_quad_b(mat, p000, p010, p110, p100, center)
	_add_quad_b(mat, p001, p101, p111, p011, center)
	_add_quad_b(mat, p000, p100, p101, p001, center)
	_add_quad_b(mat, p010, p011, p111, p110, center)
	_add_quad_b(mat, p000, p001, p011, p010, center)
	_add_quad_b(mat, p100, p110, p111, p101, center)

func add_crystal_b(origin: Vector3, direction: Vector3, length: float, radius: float, sides: int, bulge_pos: float, back_tip_len: float, roll: float, mat: int = MAT_EMIT) -> void:
	var orient := rot_from_z_to(direction) * Basis(Vector3(0, 0, 1), roll)
	var tip := origin + orient * Vector3(0, 0, length)
	var tail := origin + orient * Vector3(0, 0, -back_tip_len * length)
	var base_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		base_ring.append(origin + orient * Vector3(cos(ang) * radius * 0.72, sin(ang) * radius * 0.72, 0))
		mid_ring.append(origin + orient * Vector3(cos(ang) * radius, sin(ang) * radius, length * bulge_pos))
	for i in sides:
		var j := (i + 1) % sides
		_add_face_b(mat, tail, base_ring[j], base_ring[i], origin)
		_add_quad_b(mat, base_ring[i], base_ring[j], mid_ring[j], mid_ring[i], origin + orient * Vector3(0, 0, length * bulge_pos * 0.5))
		_add_face_b(mat, mid_ring[i], mid_ring[j], tip, origin + orient * Vector3(0, 0, length * 0.6))

func _ring_points(ring: Array) -> Array[Vector3]:
	var y: float = float(ring[0]) * (car_length / 4.60)
	var sx := car_width / 2.10
	var points: Array[Vector3] = []
	points.append(Vector3(float(ring[1]) * sx, y, float(ring[5])))
	points.append(Vector3(float(ring[2]) * sx, y, float(ring[6])))
	points.append(Vector3(float(ring[3]) * sx, y, float(ring[7])))
	points.append(Vector3(float(ring[4]) * sx, y, float(ring[8])))
	points.append(Vector3(-float(ring[4]) * sx, y, float(ring[8])))
	points.append(Vector3(-float(ring[3]) * sx, y, float(ring[7])))
	points.append(Vector3(-float(ring[2]) * sx, y, float(ring[6])))
	points.append(Vector3(-float(ring[1]) * sx, y, float(ring[5])))
	return points

func _build_chassis() -> void:
	var sx := car_width / 2.10
	var sy := car_length / 4.60
	var rings: Array = []
	for row in BODY_RINGS:
		rings.append(_ring_points(row))
	for seg_i in 8:
		for k in 8:
			var mat := MAT_PAINT
			if k in [0, 6, 7] or (k == 3 and seg_i in [2, 4]) or (k in [2, 4] and seg_i in [2, 3, 4]):
				mat = MAT_OBSIDIAN
			var a: Vector3 = rings[seg_i][k]
			var b: Vector3 = rings[seg_i][(k + 1) % 8]
			var c: Vector3 = rings[seg_i + 1][(k + 1) % 8]
			var d: Vector3 = rings[seg_i + 1][k]
			var ctr := (a + b + c + d) * 0.25
			_add_quad_b(mat, a, b, c, d, ctr - Vector3(0, 0.3, 0))
	var rear_center := Vector3(0, -2.30 * sy, 0.55)
	for k in 7:
		_add_face_b(MAT_PAINT, rings[0][0], rings[0][k + 1], rings[0][k], rear_center)
	var front_center := Vector3(0, 2.30 * sy, 0.50)
	for k in 7:
		_add_face_b(MAT_PAINT, rings[8][0], rings[8][k], rings[8][k + 1], front_center)

	for side in [-1.0, 1.0]:
		for ay in [-wheel_base_y, wheel_base_y]:
			add_box_b(Vector3(side * 0.96 * sx, ay, wheel_radius + 0.34), Vector3(0.24 * sx, 1.06 * sy, 0.24), Vector3.ZERO, Vector2(0.82, 0.78), MAT_PAINT)
			add_box_b(Vector3(side * 0.99 * sx, ay, wheel_radius + 0.24), Vector3(0.14 * sx, 0.96 * sy, 0.10), Vector3.ZERO, Vector2(0.95, 0.90), MAT_OBSIDIAN)

	add_box_b(Vector3(0, 2.26 * sy, 0.36), Vector3(1.94 * sx, 0.34 * sy, 0.24), Vector3.ZERO, Vector2(0.96, 0.88), MAT_OBSIDIAN)
	add_box_b(Vector3(0, 2.38 * sy, 0.22), Vector3(2.06 * sx, 0.28 * sy, 0.10), Vector3.ZERO, Vector2(0.96, 0.85), MAT_OBSIDIAN)
	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 0.72 * sx, 2.30 * sy, 0.35), Vector3(0.38 * sx, 0.22 * sy, 0.18), Vector3.ZERO, Vector2.ONE, MAT_PAINT)

	add_box_b(Vector3(0, -2.26 * sy, 0.42), Vector3(2.02 * sx, 0.32 * sy, 0.34), Vector3.ZERO, Vector2(0.97, 0.88), MAT_OBSIDIAN)
	add_box_b(Vector3(0, -2.38 * sy, 0.26), Vector3(1.96 * sx, 0.20 * sy, 0.14), Vector3.ZERO, Vector2.ONE, MAT_OBSIDIAN)
	for fx in [-0.68, -0.24, 0.24, 0.68]:
		add_box_b(Vector3(fx * sx, -2.36 * sy, 0.27), Vector3(0.07 * sx, 0.28 * sy, 0.18), Vector3.ZERO, Vector2.ONE, MAT_OBSIDIAN)
	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 0.50 * sx, -2.36 * sy, 0.38), Vector3(0.24 * sx, 0.26 * sy, 0.16), Vector3.ZERO, Vector2.ONE, MAT_OBSIDIAN)
		add_box_b(Vector3(side * 0.50 * sx, -2.47 * sy, 0.38), Vector3(0.16 * sx, 0.06 * sy, 0.10), Vector3.ZERO, Vector2.ONE, MAT_EMIT)
		add_box_b(Vector3(side * 1.02 * sx, 0.66 * sy, 0.90), Vector3(0.22 * sx, 0.24 * sy, 0.12), Vector3(0, -0.15 * side, -0.24 * side), Vector2(0.82, 0.72), MAT_PAINT)
	add_box_b(Vector3(0, 1.44 * sy, 0.80), Vector3(0.58 * sx, 0.68 * sy, 0.08), Vector3(0.14, 0, 0), Vector2(0.82, 0.78), MAT_OBSIDIAN)

	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 0.97 * sx, 0, 0.29), Vector3(0.08 * sx, 1.78 * sy, 0.06), Vector3.ZERO, Vector2.ONE, MAT_EMIT)
		add_box_b(Vector3(side * 0.42 * sx, 1.46 * sy, 0.80), Vector3(0.07 * sx, 1.24 * sy, 0.05), Vector3(0.16, 0, 0.12 * side), Vector2.ONE, MAT_EMIT)
		add_box_b(Vector3(side * 0.62 * sx, -0.20 * sy, 1.26), Vector3(0.06 * sx, 0.84 * sy, 0.05), Vector3.ZERO, Vector2.ONE, MAT_EMIT)
		add_box_b(Vector3(side * 0.96 * sx, -1.62 * sy, 0.88), Vector3(0.06 * sx, 0.82 * sy, 0.05), Vector3(-0.05, 0, 0), Vector2.ONE, MAT_EMIT)
		add_box_b(Vector3(side * 0.62 * sx, 2.24 * sy, 0.54), Vector3(0.48 * sx, 0.14 * sy, 0.09), Vector3(0, 0, -0.18 * side), Vector2.ONE, MAT_EMIT)
	add_box_b(Vector3(0, 2.48 * sy, 0.23), Vector3(1.84 * sx, 0.06 * sy, 0.05), Vector3.ZERO, Vector2.ONE, MAT_EMIT)
	add_box_b(Vector3(0, -2.31 * sy, 0.78), Vector3(1.80 * sx, 0.09 * sy, 0.10), Vector3.ZERO, Vector2.ONE, MAT_EMIT)
	add_box_b(Vector3(0, -2.33 * sy, 0.68), Vector3(0.72 * sx, 0.07 * sy, 0.05), Vector3.ZERO, Vector2.ONE, MAT_EMIT)


func _build_bodywork_details() -> void:
	var sx := car_width / 2.10
	var sy := car_length / 4.60

	# Layered carbon side skirts and their raised painted shoulder.
	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 1.005 * sx, 0.0, 0.235), Vector3(0.105 * sx, 1.62 * sy, 0.105), Vector3(0.0, 0.0, -0.035 * side), Vector2(0.92, 0.82), MAT_OBSIDIAN)
		add_box_b(Vector3(side * 1.025 * sx, 0.0, 0.292), Vector3(0.055 * sx, 1.46 * sy, 0.035), Vector3(0.0, 0.0, -0.035 * side), Vector2.ONE, MAT_PAINT)

		# Front corner canards extend the splitter into the front wheel wake.
		add_box_b(Vector3(side * 0.835 * sx, 2.245 * sy, 0.275), Vector3(0.34 * sx, 0.22 * sy, 0.065), Vector3(0.0, 0.0, -0.24 * side), Vector2(0.82, 0.72), MAT_OBSIDIAN)
		add_box_b(Vector3(side * 0.955 * sx, 2.205 * sy, 0.315), Vector3(0.16 * sx, 0.12 * sy, 0.045), Vector3(0.0, 0.0, -0.24 * side), Vector2.ONE, MAT_PAINT)


	# A narrow raised splitter edge gives the front lip a second material break.
	add_box_b(Vector3(0.0, 2.445 * sy, 0.145), Vector3(2.12 * sx, 0.105 * sy, 0.038), Vector3.ZERO, Vector2(0.97, 0.90), MAT_OBSIDIAN)

	# Sculpted wheel-arch lips follow the tyre radius instead of using square guards.
	for side in [-1.0, 1.0]:
		for wheel_y in [-wheel_base_y, wheel_base_y]:
			_build_wheel_arch(side, wheel_y, sx)

	# Functional-looking bonnet extractor banks: recessed black wells with raised slats.
	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 0.465 * sx, 1.035 * sy, 1.015), Vector3(0.265 * sx, 0.445 * sy, 0.026), Vector3(0.0, 0.0, -0.025 * side), Vector2(0.88, 0.92), MAT_OBSIDIAN)
		for louver in range(3):
			var louver_y := (0.885 + float(louver) * 0.145) * sy
			add_box_b(Vector3(side * 0.465 * sx, louver_y, 1.034), Vector3(0.225 * sx, 0.028 * sy, 0.018), Vector3(0.0, 0.0, -0.025 * side), Vector2.ONE, MAT_PAINT)

	# Rear diffuser fences are separated from the undertray for a readable layered silhouette.
	for fin_x in [-0.78, -0.48, 0.0, 0.48, 0.78]:
		add_box_b(Vector3(fin_x * sx, -2.205 * sy, 0.255), Vector3(0.038 * sx, 0.40 * sy, 0.205), Vector3(0.0, 0.0, 0.0), Vector2(0.78, 0.88), MAT_OBSIDIAN)
	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 0.91 * sx, -2.19 * sy, 0.36), Vector3(0.13 * sx, 0.34 * sy, 0.085), Vector3(0.0, 0.0, 0.08 * side), Vector2(0.84, 0.90), MAT_PAINT)


func _build_wheel_arch(side: float, wheel_y: float, sx: float) -> void:
	var segments := 12
	var arch_radius := wheel_radius * 1.13
	var segment_angle := PI / float(segments)
	for i in range(segments):
		var angle := (float(i) + 0.5) * segment_angle
		var arch_y := wheel_y + cos(angle) * arch_radius
		var arch_z := wheel_radius + sin(angle) * arch_radius
		var segment_length := arch_radius * segment_angle * 1.12
		add_box_b(
			Vector3(side * 1.045 * sx, arch_y, arch_z),
			Vector3(0.052 * sx, segment_length, 0.052),
			Vector3(angle + PI * 0.5, 0.0, 0.0),
			Vector2.ONE,
			MAT_OBSIDIAN
		)
		# Small machined retainers make the arch trim read as an assembled panel.
		if i in [1, 5, 10]:
			add_box_b(
				Vector3(side * 1.076 * sx, arch_y, arch_z),
				Vector3(0.018 * sx, 0.035, 0.035),
				Vector3.ZERO,
				Vector2.ONE,
				MAT_PAINT
			)


func _build_spoiler() -> void:
	var sx := car_width / 2.10
	var sy := car_length / 4.60
	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 0.58 * sx, -1.96 * sy, 1.15), Vector3(0.12 * sx, 0.34 * sy, 0.52), Vector3(0.38, 0, 0), Vector2(0.80, 0.70), MAT_OBSIDIAN)
	add_box_b(Vector3(0, -2.14 * sy, 1.40), Vector3(2.22 * sx, 0.44 * sy, 0.09), Vector3(-0.14, 0, 0), Vector2(0.98, 0.90), MAT_PAINT)
	add_box_b(Vector3(0, -1.94 * sy, 1.38), Vector3(2.16 * sx, 0.06 * sy, 0.05), Vector3(-0.14, 0, 0), Vector2.ONE, MAT_EMIT)
	for side in [-1.0, 1.0]:
		add_box_b(Vector3(side * 1.12 * sx, -2.14 * sy, 1.42), Vector3(0.08 * sx, 0.58 * sy, 0.34), Vector3(0.08, -0.10 * side, 0), Vector2(0.85, 0.75), MAT_OBSIDIAN)
		add_crystal_b(Vector3(side * 1.14 * sx, -2.26 * sy, 1.54), Vector3(0.28 * side, -0.88, 0.38), 0.58, 0.09, 5, 0.28, 0.12, 0.4 * side)
	for spike in BURST_SPIKES:
		var ox: float = spike[0]
		add_crystal_b(Vector3(ox * sx, -2.30 * sy, 1.44), Vector3(float(spike[3]), -0.92, float(spike[4])), float(spike[1]), float(spike[2]), 5, 0.28, 0.12, ox * 1.3)

func _add_wheel_face(mat: int, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	_add_face_b(mat, a, b, c, center)

func _build_wheel(center: Vector3, right: bool) -> void:
	var half_w := wheel_width * 0.5
	var r_outer := wheel_radius
	var r_rim := wheel_radius * 0.66
	var r_hub := wheel_radius * 0.36
	var side := 1.0 if right else -1.0
	var sy := car_length / 4.60
	var sx := car_width / 2.10
	var tread_x := [-0.82 * half_w, -half_w, half_w, 0.82 * half_w]
	var tread_r := [0.94 * r_outer, r_outer, r_outer, 0.94 * r_outer]
	var outer: Array[Vector3] = []
	var rim: Array[Vector3] = []
	var dish: Array[Vector3] = []
	for i in wheel_sides:
		var ang := TAU * float(i) / float(wheel_sides) + PI / float(wheel_sides)
		outer.append(Vector3(center.x, center.y + cos(ang) * r_outer, center.z + sin(ang) * r_outer))
		rim.append(Vector3(center.x, center.y + cos(ang) * r_rim, center.z + sin(ang) * r_rim))
		dish.append(Vector3(center.x, center.y + cos(ang) * r_hub, center.z + sin(ang) * r_hub))
	for i in wheel_sides:
		var j := (i + 1) % wheel_sides
		for band in 3:
			var x0: float = tread_x[band]
			var x1: float = tread_x[band + 1]
			var r0: float = tread_r[band]
			var r1: float = tread_r[band + 1]
			var ang0 := TAU * float(i) / float(wheel_sides) + PI / float(wheel_sides)
			var ang1 := TAU * float(j) / float(wheel_sides) + PI / float(wheel_sides)
			var a := Vector3(center.x + x0, center.y + cos(ang0) * r0, center.z + sin(ang0) * r0)
			var b := Vector3(center.x + x1, center.y + cos(ang0) * r0, center.z + sin(ang0) * r0)
			var c := Vector3(center.x + x1, center.y + cos(ang1) * r1, center.z + sin(ang1) * r1)
			var d := Vector3(center.x + x0, center.y + cos(ang1) * r1, center.z + sin(ang1) * r1)
			_add_quad_b(MAT_RUBBER, a, b, c, d, center)
		for sgn in [-1.0, 1.0]:
			var xo := center.x + sgn * 0.88 * half_w
			var xr := center.x + sgn * 0.56 * half_w
			var a1 := Vector3(xo, outer[i].y, outer[i].z)
			var b1 := Vector3(xo, outer[j].y, outer[j].z)
			var c1 := Vector3(center.x + sgn * 0.88 * half_w, rim[j].y, rim[j].z)
			var d1 := Vector3(center.x + sgn * 0.88 * half_w, rim[i].y, rim[i].z)
			_add_quad_b(MAT_RUBBER, a1, b1, c1, d1, center)
			var e := Vector3(center.x + sgn * 0.56 * half_w, rim[i].y, rim[i].z)
			var f := Vector3(center.x + sgn * 0.56 * half_w, rim[j].y, rim[j].z)
			var g := Vector3(xr, dish[j].y, dish[j].z)
			var h := Vector3(xr, dish[i].y, dish[i].z)
			_add_quad_b(MAT_PAINT, e, f, g, h, center)
			_add_face_b(MAT_OBSIDIAN, Vector3(center.x + sgn * 0.56 * half_w, center.y, center.z), g, h, center)
	for i in 4:
		var ang := PI * 0.5 * float(i) + PI * 0.25
		add_box_b(Vector3(center.x + side * 0.92 * half_w, center.y + cos(ang) * r_rim * 0.80, center.z + sin(ang) * r_rim * 0.80), Vector3(0.06, 0.08, 0.14), Vector3(ang, 0, 0), Vector2.ONE, MAT_EMIT)
	add_crystal_b(Vector3(center.x + side * 0.58 * half_w, center.y, center.z), Vector3(side, 0, 0), 0.28, r_hub * 0.96, 6, 0.35, 0.05, 0.0)

func _build_wheels() -> void:
	var sx := car_width / 2.10
	for wheel in [
		[Vector3(-track_x * sx, wheel_base_y, wheel_radius), false],
		[Vector3(track_x * sx, wheel_base_y, wheel_radius), true],
		[Vector3(-track_x * sx, -wheel_base_y, wheel_radius), false],
		[Vector3(track_x * sx, -wheel_base_y, wheel_radius), true]
	]:
		_build_wheel(wheel[0], wheel[1])

func _build_exhaust_burst() -> void:
	var sx := car_width / 2.10
	var sy := car_length / 4.60
	for side in [-1.0, 1.0]:
		var ox := side * 0.50 * sx
		var oy := -2.44 * sy
		var oz := 0.38
		add_crystal_b(Vector3(ox, oy, oz), Vector3(side * 0.04, -1, 0.03), flame_length, 0.14, 6, 0.22, 0.08, 0.3)
		for i in 4:
			var ang := TAU * float(i) / 4.0 + 0.4
			add_crystal_b(Vector3(ox + cos(ang) * 0.07, oy - 0.04, oz + sin(ang) * 0.05), Vector3(cos(ang) * 0.30, -0.94, sin(ang) * 0.22), flame_length * _rng.randf_range(0.55, 0.85), _rng.randf_range(0.055, 0.085), 5, 0.26, 0.05, _rng.randf_range(0.0, PI))
	for i in burst_crystal_count:
		var t := float(i) / float(maxi(1, burst_crystal_count - 1))
		var side := -1.0 if i % 2 == 0 else 1.0
		var ox := side * _rng.randf_range(0.08, burst_spread_x) * (0.45 + 0.65 * t)
		var oy := -2.56 * sy - _rng.randf_range(0.10, 1.38)
		var oz := maxf(0.12, 0.36 + _rng.randf_range(-0.22, burst_spread_z) * (0.5 + 0.6 * t))
		var radius := _rng.randf_range(0.05, 0.14) * (1.15 - 0.55 * t)
		var length := _rng.randf_range(0.24, 0.58) * (1.10 - 0.45 * t)
		var dir := Vector3(side * _rng.randf_range(0.10, 0.50), -1.0, _rng.randf_range(-0.18, 0.38))
		var sides := [4, 5, 6][_rng.randi_range(0, 2)]
		add_crystal_b(Vector3(ox, oy, oz), dir, length, radius, sides, _rng.randf_range(0.24, 0.42), 0.35, _rng.randf_range(0.0, PI))

func _commit_meshes() -> void:
	var names := ["RM_Paint", "RM_Obsidian", "RM_Emission", "RM_Rubber"]
	for i in 4:
		var mesh := _tools[i].commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[i])
		var mi := MeshInstance3D.new()
		mi.name = names[i]
		mi.mesh = mesh
		_generated_root.add_child(mi)
		mi.owner = get_tree().edited_scene_root if Engine.is_editor_hint() else null

func _build_preview_rig() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(24, 24)
	var floor := MeshInstance3D.new()
	floor.name = "Preview_Floor"
	floor.mesh = floor_mesh
	floor.position.y = -0.015
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#12121a")
	floor_mat.metallic = 0.25
	floor_mat.roughness = 0.55
	floor.material_override = floor_mat
	_generated_root.add_child(floor)

	var light := DirectionalLight3D.new()
	light.name = "Preview_Key_Light"
	light.light_energy = 1.6
	light.shadow_enabled = true
	light.rotation_degrees = Vector3(-42, -35, 0)
	_generated_root.add_child(light)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0d0d14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#242436")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.8
	env.glow_bloom = 0.15
	var world := WorldEnvironment.new()
	world.name = "Preview_World_Environment"
	world.environment = env
	_generated_root.add_child(world)

	var camera := Camera3D.new()
	camera.name = "Preview_Camera"
	camera.position = Vector3(4.2, 2.2, 5.4)
	camera.look_at(Vector3(0.0, 0.65, 0.7), Vector3.UP)
	camera.current = true
	_generated_root.add_child(camera)
