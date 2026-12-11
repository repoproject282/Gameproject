extends Node3D
## Lightweight original finale arena dressing. Visual-only, batched repeated pylons and lights.

const PYLON_COUNT := 8
const ARENA_RADIUS := 14.0
const PHASE_LABELS: Array[String] = ["", "OPENING ASSAULT", "ESCALATION", "FINAL DESPERATION"]
const PHASE_COLORS: Array[Color] = [
	Color(0.0, 0.0, 0.0),
	Color(0.12, 0.72, 1.0),
	Color(1.0, 0.48, 0.12),
	Color(1.0, 0.12, 0.045)
]
const PHASE_BLEND_RESPONSE := 4.6
const VICTORY_FADE_SECONDS := 0.9

var _outer_ring: MeshInstance3D
var _inner_ring: MeshInstance3D
var _pylon_material: StandardMaterial3D
var _beacon_material: StandardMaterial3D
var _ring_material: StandardMaterial3D
var _encounter_title: Label3D
var _elapsed := 0.0
var _phase := 1
var _target_phase_color := PHASE_COLORS[1]
var _victory_clear_remaining := 0.0
var _built := false

func configure(centre: Vector3) -> void:
	global_position = centre
	if _built:
		return
	_build_arena()
	_built = true
	set_phase(1)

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

func _add_multimesh(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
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
	add_child(instance)
	return instance

func _build_arena() -> void:
	var floor := MeshInstance3D.new()
	floor.name = "BossArena_CombatDeck"
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = ARENA_RADIUS
	floor_mesh.bottom_radius = ARENA_RADIUS
	floor_mesh.height = 0.14
	floor_mesh.radial_segments = 64
	floor.mesh = floor_mesh
	floor.position.y = -0.09
	var floor_material := _make_material(Color(0.025, 0.045, 0.075), 0.36, 0.74)
	floor.material_override = floor_material
	floor.add_to_group("boss_arena_visuals")
	add_child(floor)

	var outer_mesh := TorusMesh.new()
	outer_mesh.inner_radius = ARENA_RADIUS - 0.45
	outer_mesh.outer_radius = ARENA_RADIUS - 0.20
	outer_mesh.rings = 48
	outer_mesh.ring_segments = 12
	_outer_ring = MeshInstance3D.new()
	_outer_ring.name = "BossArena_OuterEnergyRing"
	_outer_ring.mesh = outer_mesh
	_outer_ring.rotation_degrees.x = 90.0
	_outer_ring.position.y = 0.025
	_ring_material = _make_material(Color(0.06, 0.48, 0.72), 0.22, 0.26, 1.35)
	_outer_ring.material_override = _ring_material
	_outer_ring.add_to_group("boss_arena_visuals")
	add_child(_outer_ring)

	var inner_mesh := TorusMesh.new()
	inner_mesh.inner_radius = 8.8
	inner_mesh.outer_radius = 9.02
	inner_mesh.rings = 40
	inner_mesh.ring_segments = 10
	_inner_ring = MeshInstance3D.new()
	_inner_ring.name = "BossArena_InnerCombatRing"
	_inner_ring.mesh = inner_mesh
	_inner_ring.rotation_degrees.x = 90.0
	_inner_ring.position.y = 0.03
	_inner_ring.material_override = _ring_material
	_inner_ring.add_to_group("boss_arena_visuals")
	add_child(_inner_ring)

	_pylon_material = _make_material(Color(0.035, 0.085, 0.14), 0.78, 0.32)
	_beacon_material = _make_material(Color(0.10, 0.74, 1.0), 0.18, 0.20, 1.7)
	var pylon_mesh := BoxMesh.new()
	pylon_mesh.size = Vector3(0.48, 5.8, 0.48)
	var beacon_mesh := CylinderMesh.new()
	beacon_mesh.top_radius = 0.22
	beacon_mesh.bottom_radius = 0.28
	beacon_mesh.height = 0.56
	beacon_mesh.radial_segments = 10
	var pylon_transforms: Array[Transform3D] = []
	var beacon_transforms: Array[Transform3D] = []
	for index in range(PYLON_COUNT):
		var angle := float(index) * TAU / float(PYLON_COUNT)
		var position := Vector3(cos(angle) * 11.8, 2.9, sin(angle) * 11.8)
		pylon_transforms.append(Transform3D(Basis(Vector3.UP, -angle), position))
		beacon_transforms.append(Transform3D(Basis(Vector3.UP, -angle), position + Vector3.UP * 3.05))
	_add_multimesh("BossArena_PylonFleet", pylon_mesh, _pylon_material, pylon_transforms)
	_add_multimesh("BossArena_BeaconFleet", beacon_mesh, _beacon_material, beacon_transforms)

	var tick_mesh := BoxMesh.new()
	tick_mesh.size = Vector3(0.10, 0.025, 1.0)
	var tick_material := _make_material(Color(0.18, 0.26, 0.35), 0.42, 0.55, 0.22)
	var tick_transforms: Array[Transform3D] = []
	for index in range(32):
		var angle := float(index) * TAU / 32.0
		var basis := Basis(Vector3.UP, -angle)
		var position := Vector3(cos(angle) * 10.7, 0.035, sin(angle) * 10.7)
		tick_transforms.append(Transform3D(basis, position))
	_add_multimesh("BossArena_RadialMarkers", tick_mesh, tick_material, tick_transforms)

	for index in range(4):
		var angle := float(index) * TAU / 4.0 + PI * 0.25
		var area_light := OmniLight3D.new()
		area_light.name = "BossArena_PhaseLight_%02d" % index
		area_light.position = Vector3(cos(angle) * 10.2, 4.6, sin(angle) * 10.2)
		area_light.light_color = Color(0.12, 0.62, 1.0)
		area_light.light_energy = 0.8
		area_light.omni_range = 9.0
		area_light.shadow_enabled = false
		add_child(area_light)

	_encounter_title = Label3D.new()
	_encounter_title.name = "BossArena_EncounterTitle"
	_encounter_title.text = "THE LAST BEACON  //  OPENING ASSAULT"
	_encounter_title.position = Vector3(0.0, 8.0, 0.0)
	_encounter_title.font_size = 36
	_encounter_title.pixel_size = 0.012
	_encounter_title.modulate = Color(0.35, 0.86, 1.0)
	_encounter_title.outline_size = 8
	_encounter_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_encounter_title)

	var pylons := get_node_or_null("BossArena_PylonFleet") as MultiMeshInstance3D
	var beacons := get_node_or_null("BossArena_BeaconFleet") as MultiMeshInstance3D
	var radial_markers := get_node_or_null("BossArena_RadialMarkers") as MultiMeshInstance3D
	var phase_light_count := 0
	for child in get_children():
		if child is OmniLight3D:
			phase_light_count += 1
	var pylon_count := pylons.multimesh.instance_count if pylons != null and pylons.multimesh != null else 0
	var beacon_count := beacons.multimesh.instance_count if beacons != null and beacons.multimesh != null else 0
	var marker_count := radial_markers.multimesh.instance_count if radial_markers != null and radial_markers.multimesh != null else 0
	var passed := _outer_ring != null and _inner_ring != null and get_node_or_null("BossArena_EncounterTitle") is Label3D
	passed = passed and pylon_count == PYLON_COUNT and beacon_count == PYLON_COUNT
	passed = passed and marker_count == 32 and phase_light_count == 4
	print("BOSS_ARENA_DRESSING=%s|PYLONS=%d|BEACONS=%d|RADIAL_MARKERS=%d|LIGHTS=%d" % [
		"PASS" if passed else "FAIL", pylon_count, beacon_count, marker_count, phase_light_count
	])
	if not passed:
		push_error("Finale boss arena visual inventory validation failed.")

func set_phase(phase: int) -> void:
	_phase = clampi(phase, 1, 3)
	_target_phase_color = PHASE_COLORS[_phase]
	if _encounter_title != null:
		_encounter_title.text = "THE LAST BEACON  //  " + PHASE_LABELS[_phase]
	print("BOSS_ARENA_PHASE_PROFILE=%d|TITLE=%s|TARGET_COLOR=%s" % [_phase, PHASE_LABELS[_phase], str(_target_phase_color)])

func play_victory_clear() -> void:
	_victory_clear_remaining = VICTORY_FADE_SECONDS

func _process(delta: float) -> void:
	if not _built or not is_visible_in_tree():
		return
	var safe_delta := clampf(delta, 0.0, 0.10)
	_elapsed += safe_delta
	var blend := 1.0 - exp(-PHASE_BLEND_RESPONSE * safe_delta)
	# Smoothly transition the arena instead of abruptly recolouring every phase.
	if _ring_material != null:
		_ring_material.albedo_color = _ring_material.albedo_color.lerp(_target_phase_color, blend)
		_ring_material.emission = _ring_material.emission.lerp(_target_phase_color, blend)
	if _beacon_material != null:
		_beacon_material.albedo_color = _beacon_material.albedo_color.lerp(_target_phase_color.lightened(0.12), blend)
		_beacon_material.emission = _beacon_material.emission.lerp(_target_phase_color, blend)
	if _pylon_material != null:
		var target_pylon := Color(0.025, 0.045, 0.08).lerp(_target_phase_color.darkened(0.72), 0.25)
		_pylon_material.albedo_color = _pylon_material.albedo_color.lerp(target_pylon, blend)
	var phase_rate := 1.6 + float(_phase) * 0.38
	var pulse := 1.0 + sin(_elapsed * phase_rate) * (0.06 + float(_phase) * 0.018)
	if _outer_ring != null:
		_outer_ring.rotation.y += safe_delta * (0.10 + float(_phase) * 0.06)
		_outer_ring.scale = Vector3.ONE * (1.0 + (pulse - 1.0) * 0.025)
	if _inner_ring != null:
		_inner_ring.rotation.y -= safe_delta * (0.065 + float(_phase) * 0.012)
		_inner_ring.scale = Vector3.ONE * (1.0 - (pulse - 1.0) * 0.018)
	if _ring_material != null:
		_ring_material.emission_energy_multiplier = 1.35 * pulse
	if _beacon_material != null:
		_beacon_material.emission_energy_multiplier = 1.7 * (0.95 + (pulse - 1.0) * 1.4)
	for child in get_children():
		if child is OmniLight3D:
			var phase_light := child as OmniLight3D
			phase_light.light_color = phase_light.light_color.lerp(_target_phase_color, blend)
			phase_light.light_energy = (0.72 + float(_phase) * 0.14) * pulse
	if _victory_clear_remaining > 0.0:
		_victory_clear_remaining = maxf(0.0, _victory_clear_remaining - safe_delta)
		var fade := _victory_clear_remaining / VICTORY_FADE_SECONDS
		if _ring_material != null:
			_ring_material.emission_energy_multiplier = 1.35 * fade
		if _beacon_material != null:
			_beacon_material.emission_energy_multiplier = 1.7 * fade
		for child in get_children():
			if child is OmniLight3D:
				(child as OmniLight3D).light_energy = (0.72 + float(_phase) * 0.14) * fade
		if _victory_clear_remaining <= 0.0:
			queue_free()
