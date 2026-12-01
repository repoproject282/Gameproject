extends Node3D
## Fixed-capacity pool for lightweight, reusable combat impact rings.

const POOL_CAPACITY := 12
const EFFECT_LIFETIME := 0.34

var _effects: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _remaining: Array[float] = []
var _next_slot := 0

func _ready() -> void:
	add_to_group("combat_effect_pool")
	for index in range(POOL_CAPACITY):
		var ring := MeshInstance3D.new()
		ring.name = "PooledImpact_%02d" % index
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.22
		ring_mesh.outer_radius = 0.38
		ring.mesh = ring_mesh
		ring.rotation_degrees.x = 90.0
		ring.visible = false
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.16, 0.82, 1.0, 0.0)
		material.emission_enabled = true
		material.emission = Color(0.08, 0.68, 1.0)
		material.emission_energy_multiplier = 1.5
		ring.material_override = material
		add_child(ring)
		_effects.append(ring)
		_materials.append(material)
		_remaining.append(0.0)

func spawn_impact(world_position: Vector3, strength: float = 1.0) -> void:
	if _effects.is_empty():
		return
	var slot := _next_slot
	_next_slot = (_next_slot + 1) % _effects.size()
	var ring := _effects[slot]
	ring.global_position = world_position + Vector3.UP * 0.06
	ring.scale = Vector3.ONE * clampf(0.7 + strength * 0.18, 0.7, 1.1)
	ring.visible = true
	_remaining[slot] = EFFECT_LIFETIME
	_materials[slot].albedo_color = Color(0.16, 0.82, 1.0, 0.82)

func _process(delta: float) -> void:
	for index in range(_effects.size()):
		if _remaining[index] <= 0.0:
			continue
		_remaining[index] = maxf(0.0, _remaining[index] - delta)
		if _remaining[index] <= 0.0:
			_effects[index].visible = false
			continue
		var progress: float = 1.0 - _remaining[index] / EFFECT_LIFETIME
		_effects[index].scale = Vector3.ONE * lerpf(0.7, 1.9, progress)
		var tint: Color = _materials[index].albedo_color
		tint.a = 0.82 * (1.0 - progress)
		_materials[index].albedo_color = tint
