extends Node3D
## QA-only ImmediateMesh gizmos and annotated telemetry HUD. No capture flag = no processing or allocations.

const HISTORY_SAMPLES := 120
const HISTORY_INTERVAL := 1.0 / 60.0
const VELOCITY_SCALE := 0.12
const CONE_RANGE := 7.5
const CONE_HALF_ANGLE := deg_to_rad(30.0)

var _hero: CharacterBody3D
var _camera: Camera3D
var _mesh: ImmediateMesh
var _gizmos: MeshInstance3D
var _line_material: StandardMaterial3D
var _hud: CanvasLayer
var _left_panel: Panel
var _right_panel: Panel
var _footer_panel: Panel
var _left: Label
var _right: Label
var _footer: Label
var _hero_tag: Label
var _history := PackedVector3Array()
var _history_valid := PackedByteArray()
var _history_cursor := 0
var _history_count := 0
var _history_timer := 0.0
var _frame_index := 0
var _property_cache: Dictionary = {}
var _elapsed := 0.0
var _clip_origin := Vector3.ZERO
var _active := false
var _modal_suppressed := false

func _ready() -> void:
	add_to_group("modal_suppressible_overlay")
	set_process(false)
	var args := OS.get_cmdline_user_args()
	var capture_flags: Array[String] = [
		"--capture-clip-a", "--capture-world-clip", "--capture-visuals-clip",
		"--capture-combat-clip", "--capture-save-clip", "--capture-flight-clip",
		"--capture-controller-clip", "--capture-ui-clip", "--capture-boss-clip",
		"--capture-world-navigation-qa"
	]
	var requested := args.has("--qa-debug-overlay")
	for flag in capture_flags:
		requested = requested or args.has(flag)
	if not requested:
		return
	call_deferred("_activate_for_capture")

func _activate_for_capture() -> void:
	await get_tree().process_frame
	_hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _hero == null:
		push_error("QA telemetry overlay requested, but no player CharacterBody3D exists.")
		return
	_clip_origin = _hero.global_position
	var game_hud := get_tree().get_first_node_in_group("game_hud")
	var modal_backdrop := game_hud.get("modal_backdrop") as Control if game_hud != null else null
	_modal_suppressed = modal_backdrop != null and modal_backdrop.visible
	_history.resize(HISTORY_SAMPLES)
	_history_valid.resize(HISTORY_SAMPLES)
	_history_valid.fill(0)
	_mesh = ImmediateMesh.new()
	_gizmos = MeshInstance3D.new()
	_gizmos.name = "QATelemetryGizmos"
	_gizmos.mesh = _mesh
	_gizmos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_material = StandardMaterial3D.new()
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.vertex_color_use_as_albedo = true
	_line_material.no_depth_test = true
	_line_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gizmos.material_override = _line_material
	add_child(_gizmos)
	_gizmos.visible = not _modal_suppressed

	_hud = CanvasLayer.new()
	_hud.name = "QATelemetryHUD"
	_hud.layer = 120
	_hud.visible = not _modal_suppressed
	add_child(_hud)
	_left_panel = _make_panel(Color(0.18, 0.82, 0.48, 0.92))
	_right_panel = _make_panel(Color(0.10, 0.72, 0.92, 0.92))
	_footer_panel = _make_panel(Color(0.92, 0.72, 0.20, 0.92))
	_left = _make_label(16, Color(0.78, 1.0, 0.82))
	_right = _make_label(16, Color(0.68, 0.96, 1.0))
	_footer = _make_label(15, Color(1.0, 0.96, 0.76))
	_hero_tag = _make_label(14, Color.WHITE)
	_hud.add_child(_left_panel)
	_hud.add_child(_right_panel)
	_hud.add_child(_footer_panel)
	_left_panel.add_child(_left)
	_right_panel.add_child(_right)
	_footer_panel.add_child(_footer)
	_hud.add_child(_hero_tag)
	_layout_hud()
	get_viewport().size_changed.connect(_layout_hud)
	_active = true
	set_process(not _modal_suppressed)
	print("QA_TELEMETRY_OVERLAY=ENABLED|GLES3_IMMEDIATE_MESH|CAPTURE_ANNOTATIONS")

func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.z_index = 1
	return label

func _make_panel(border_color: Color) -> Panel:
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.008, 0.016, 0.030, 0.985)
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	return panel

func _layout_hud() -> void:
	if _left == null:
		return
	var size := get_viewport().get_visible_rect().size
	var panel_width := maxf(150.0, minf(410.0, (size.x - 30.0) * 0.5))
	_left_panel.position = Vector2(10.0, 8.0)
	_left_panel.size = Vector2(panel_width, 224.0)
	_left.position = Vector2(10.0, 8.0)
	_left.size = Vector2(panel_width - 20.0, 208.0)
	_right_panel.position = Vector2(size.x - panel_width - 10.0, 70.0)
	_right_panel.size = Vector2(panel_width, 190.0)
	_right.position = Vector2(10.0, 8.0)
	_right.size = Vector2(panel_width - 20.0, 174.0)
	_footer_panel.position = Vector2(10.0, maxf(8.0, size.y - 42.0))
	_footer_panel.size = Vector2(maxf(150.0, size.x - 20.0), 34.0)
	_footer.position = Vector2(8.0, 4.0)
	_footer.size = Vector2(maxf(134.0, size.x - 36.0), 26.0)
	_hero_tag.size = Vector2(170.0, 24.0)

func set_modal_suppressed(suppressed: bool) -> void:
	_modal_suppressed = suppressed
	visible = not suppressed
	if _hud != null and is_instance_valid(_hud):
		_hud.visible = not suppressed
	if _gizmos != null and is_instance_valid(_gizmos):
		_gizmos.visible = not suppressed
	set_process(_active and not suppressed)


func _process(delta: float) -> void:
	if _modal_suppressed or not _active or _hero == null or not is_instance_valid(_hero):
		return
	_elapsed += delta
	_frame_index += 1
	_camera = get_viewport().get_camera_3d()
	_history_timer += delta
	if _history_timer >= HISTORY_INTERVAL:
		_history_timer = fmod(_history_timer, HISTORY_INTERVAL)
		_record_position(_hero.global_position)
	_update_hud()
	_draw_gizmos()

func _record_position(position: Vector3) -> void:
	_history[_history_cursor] = position
	_history_valid[_history_cursor] = 1
	_history_cursor = (_history_cursor + 1) % HISTORY_SAMPLES
	_history_count = mini(_history_count + 1, HISTORY_SAMPLES)

func _property(object: Object, property_name: String, fallback: Variant) -> Variant:
	if object == null or not is_instance_valid(object):
		return fallback
	var object_id := object.get_instance_id()
	if not _property_cache.has(object_id):
		var property_names: Dictionary = {}
		for property_info: Dictionary in object.get_property_list():
			property_names[str(property_info.get("name", ""))] = true
		_property_cache[object_id] = property_names
	var cached_names: Dictionary = _property_cache[object_id]
	if cached_names.has(property_name):
		return object.get(property_name)
	return fallback

func _update_hud() -> void:
	var velocity := _hero.velocity
	var speed := velocity.length()
	var visual := _hero.get_node_or_null("HeroVisualRoot") as Node3D
	var roll := rad_to_deg(visual.rotation.z) if visual != null else 0.0
	var state := str(_property(_hero, "flight_state", "FLIGHT" if bool(_property(_hero, "flying", false)) else "GROUND"))
	var dive_value: Variant = _property(_hero, "dive_energy", null)
	var dive_text := "%.1f%%" % (clampf(float(dive_value), 0.0, 1.0) * 100.0) if dive_value != null else "N/A"
	var travel := get_tree().get_first_node_in_group("global_travel_system")
	var cache_value: Variant = _property(travel, "_region_cache", null)
	var cache_count := (cache_value as Dictionary).size() if cache_value is Dictionary else -1
	var cache_text := str(cache_count) if cache_count >= 0 else "N/A"
	var cache_status := "OK" if cache_count >= 0 and cache_count <= 2 else ("UNKNOWN" if cache_count < 0 else "LIMIT EXCEEDED")
	var combat := _hero.get("combat") as Node
	var combo_stage := int(_property(combat, "combo_stage", 0))
	var attack_value: Variant = _property(combat, "current_attack_name", _property(combat, "attack_name", null))
	var pose_timer_value: Variant = _property(_hero, "combat_pose_timer", null)
	var pose_name_value: Variant = _property(_hero, "combat_pose_kind", null)
	if attack_value == null and pose_timer_value != null and float(pose_timer_value) > 0.0:
		attack_value = pose_name_value
	var attack := str(attack_value).to_upper() if attack_value != null and not str(attack_value).is_empty() else ("IDLE" if pose_timer_value != null else "NOT EXPOSED")
	var phase_value: Variant = _property(combat, "attack_phase", _property(combat, "frame_phase", null))
	var phase := str(phase_value).to_upper() if phase_value != null and not str(phase_value).is_empty() else "NOT EXPOSED"
	var target_distance := float(_property(combat, "target_distance", -1.0))
	var target := _property(combat, "current_target", null) as Node3D
	if target == null:
		var target_id := int(_property(combat, "_last_target_instance_id", 0))
		if target_id > 0:
			var resolved_target := instance_from_id(target_id)
			if resolved_target is Node3D and is_instance_valid(resolved_target):
				target = resolved_target as Node3D
	if target_distance < 0.0 and target != null and is_instance_valid(target):
		target_distance = _hero.global_position.distance_to(target.global_position)
	var knockback_value: Variant = _property(combat, "knockback_velocity", null)
	var knockback: Vector3 = knockback_value if typeof(knockback_value) == TYPE_VECTOR3 else Vector3.ZERO
	var knockback_text := "%.2f m/s" % knockback.length() if typeof(knockback_value) == TYPE_VECTOR3 else "N/A"
	var gravity_value: Variant = _property(_hero, "gravity_scale", null)
	var gravity_text := "%.2fx" % float(gravity_value) if gravity_value != null else "N/A"
	var combo_hits_value: Variant = _property(combat, "combo_hits", null)
	if combo_hits_value == null:
		var air_hits := int(_property(combat, "air_combo_count", 0))
		if air_hits > 0:
			combo_hits_value = air_hits
	var combo_hits_text := str(int(combo_hits_value)) if combo_hits_value != null else "N/A"
	var fov := _camera.fov if _camera != null else 0.0
	var trauma_value: Variant = _property(_hero, "camera_trauma", _property(_hero, "trauma", null))
	var trauma_text := "%.3f" % float(trauma_value) if trauma_value != null else "N/A"
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_left.text = "TRAVERSAL / WORLD\nSTATE  %s\nSPEED  %.2f m/s\nALTITUDE  %.1f m\nCLIP DISPLACEMENT  %.2f m\nDIVE ENERGY  %s\nROLL BANK  %.1f deg\nCACHED REGIONS  %s  [%s]\nFPS  %d   DRAW CALLS  %d" % [state, speed, _hero.global_position.y, _hero.global_position.distance_to(_clip_origin), dive_text, roll, cache_text, cache_status, Engine.get_frames_per_second(), draw_calls]
	var source_text := "LIVE API" if phase != "NOT EXPOSED" else ""
	_right.text = "COMBAT FRAME DATA\nATTACK  %s\nPHASE  %s\nTARGET DISTANCE  %s\nCOMBO HITS  %s (STAGE %d)\nGRAVITY SCALE  %s\nKNOCKBACK  %s%s" % [attack, phase, ("%.2f m" % target_distance) if target_distance >= 0.0 else "N/A", combo_hits_text, combo_stage, gravity_text, knockback_text, ("\nSOURCE  " + source_text) if not source_text.is_empty() else ""]
	_footer.text = "FRAME %06d   TIMESTAMP %.3f s   CAMERA FOV %.1f deg   CAMERA TRAUMA %s" % [_frame_index, _elapsed, fov, trauma_text]
	if _camera != null:
		var focus := _hero.global_position + Vector3.UP * 1.5
		if not _camera.is_position_behind(focus):
			var projected := _camera.unproject_position(focus) + Vector2(16.0, -20.0)
			var viewport_size := get_viewport().get_visible_rect().size
			_hero_tag.position = Vector2(clampf(projected.x, 4.0, maxf(4.0, viewport_size.x - _hero_tag.size.x - 4.0)), clampf(projected.y, 4.0, maxf(4.0, viewport_size.y - _hero_tag.size.y - 4.0)))
			_hero_tag.text = "HERO  %.1f m/s" % speed
		else:
			_hero_tag.text = ""

func _draw_gizmos() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _line_material)
	var origin := _hero.global_position + Vector3.UP * 1.2
	var velocity := _hero.velocity
	var speed := velocity.length()
	if speed > 0.1:
		var direction := velocity / speed
		var endpoint := origin + direction * clampf(speed * VELOCITY_SCALE, 0.8, 18.0)
		var side := direction.cross(Vector3.UP)
		if side.length_squared() < 0.001:
			side = direction.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := direction.cross(side).normalized()
		var green := Color(0.12, 1.0, 0.24)
		_line(origin, endpoint, green)
		_line(endpoint, endpoint - direction * 0.65 + side * 0.28, green)
		_line(endpoint, endpoint - direction * 0.65 - side * 0.28, green)
		_line(endpoint, endpoint - direction * 0.65 + up * 0.28, green)
	_draw_trajectory()
	_draw_combat_gizmos(origin)
	_mesh.surface_end()

func _draw_trajectory() -> void:
	if _history_count < 2:
		return
	var previous := Vector3.ZERO
	var has_previous := false
	var start := (_history_cursor - _history_count + HISTORY_SAMPLES) % HISTORY_SAMPLES
	for offset in range(_history_count):
		var index := (start + offset) % HISTORY_SAMPLES
		if _history_valid[index] == 0:
			has_previous = false
			continue
		var point := _history[index] + Vector3.UP * 0.15
		if has_previous:
			_line(previous, point, Color(0.05, 0.88, 1.0, 0.95))
		previous = point
		has_previous = true

func _draw_combat_gizmos(origin: Vector3) -> void:
	var combat := _property(_hero, "combat", null) as Node
	if combat == null:
		return
	var phase := str(_property(combat, "attack_phase", _property(combat, "frame_phase", ""))).to_upper()
	var target := _property(combat, "current_target", null) as Node3D
	var forward := -_hero.global_basis.z
	if phase == "STARTUP":
		var right := forward.cross(Vector3.UP)
		if right.length_squared() < 0.001:
			right = forward.cross(Vector3.RIGHT)
		right = right.normalized()
		var up := right.cross(forward).normalized()
		var center := origin + forward * CONE_RANGE
		var radius := tan(CONE_HALF_ANGLE) * CONE_RANGE
		for segment in range(24):
			var a0 := TAU * float(segment) / 24.0
			var a1 := TAU * float(segment + 1) / 24.0
			var p0 := center + right * cos(a0) * radius + up * sin(a0) * radius
			var p1 := center + right * cos(a1) * radius + up * sin(a1) * radius
			_line(p0, p1, Color(1.0, 0.88, 0.08))
			if segment % 3 == 0:
				_line(origin, p0, Color(1.0, 0.88, 0.08))
	if phase == "ACTIVE":
		var start_value: Variant = _property(combat, "active_hitbox_start", null)
		var end_value: Variant = _property(combat, "active_hitbox_end", null)
		var radius_value: Variant = _property(combat, "active_hitbox_radius", null)
		var hitbox_color := Color(1.0, 0.08, 0.06)
		if typeof(start_value) == TYPE_VECTOR3 and typeof(end_value) == TYPE_VECTOR3 and (typeof(radius_value) == TYPE_FLOAT or typeof(radius_value) == TYPE_INT):
			_draw_wire_capsule(start_value, end_value, maxf(float(radius_value), 0.1), hitbox_color)
		else:
			var center_value: Variant = _property(combat, "active_hitbox_center", null)
			if typeof(center_value) == TYPE_VECTOR3 and (typeof(radius_value) == TYPE_FLOAT or typeof(radius_value) == TYPE_INT):
				_draw_wire_sphere(center_value, maxf(float(radius_value), 0.1), hitbox_color)
	if phase == "HITSTOP":
		_draw_wire_sphere(origin, 1.25, Color.WHITE)
	var impact_target := _property(combat, "last_impacted_target", null) as Node3D
	var normal_value: Variant = _property(combat, "last_impact_normal", _property(impact_target, "last_impact_normal", _property(_hero, "last_impact_normal", Vector3.ZERO)))
	var normal: Vector3 = normal_value if typeof(normal_value) == TYPE_VECTOR3 else Vector3.ZERO
	if normal.length_squared() > 0.01:
		_line(origin, origin + normal.normalized() * 2.5, Color(1.0, 0.05, 0.9))

func _draw_wire_capsule(start: Vector3, finish: Vector3, radius: float, color: Color) -> void:
	var axis := finish - start
	if axis.length_squared() < 0.0001:
		_draw_wire_sphere(start, radius, color)
		return
	var direction := axis.normalized()
	var side := direction.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = direction.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := direction.cross(side).normalized()
	for segment in range(16):
		var angle := TAU * float(segment) / 16.0
		var radial := (side * cos(angle) + up * sin(angle)) * radius
		_line(start + radial, finish + radial, color)
		var next_angle := TAU * float(segment + 1) / 16.0
		var next_radial := (side * cos(next_angle) + up * sin(next_angle)) * radius
		_line(start + radial, start + next_radial, color)
		_line(finish + radial, finish + next_radial, color)
	_draw_wire_sphere(start, radius, color)
	_draw_wire_sphere(finish, radius, color)

func _draw_wire_sphere(center: Vector3, radius: float, color: Color) -> void:
	for ring in range(3):
		for segment in range(24):
			var a0 := TAU * float(segment) / 24.0
			var a1 := TAU * float(segment + 1) / 24.0
			var p0 := Vector3(cos(a0), sin(a0), 0.0) if ring == 0 else (Vector3(cos(a0), 0.0, sin(a0)) if ring == 1 else Vector3(0.0, cos(a0), sin(a0)))
			var p1 := Vector3(cos(a1), sin(a1), 0.0) if ring == 0 else (Vector3(cos(a1), 0.0, sin(a1)) if ring == 1 else Vector3(0.0, cos(a1), sin(a1)))
			_line(center + p0 * radius, center + p1 * radius, color)

func _line(from: Vector3, to: Vector3, color: Color) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(from)
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(to)
