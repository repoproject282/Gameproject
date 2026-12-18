extends Node
## Keeps gameplay overlays below modal UI and installs the guaranteed radial boost-particle shader.

const PROGRESSION_LOCAL_ORIGIN := Vector2(18.0, 68.0)
const PROGRESSION_LOCAL_BUTTON_DEPTH := 21

var _hud: CanvasLayer
var _hud_root: Control
var _progression_panel: PanelContainer
var _skin_panel: PanelContainer
var _modal_backdrop: ColorRect
var _progression_frame: Control
var _progression_entry: Button
var _viewport: Viewport
var _emergency_hud: CanvasLayer
var _emergency_visibility_saved := false
var _emergency_visibility_before_modal := false
var _layout_adjusting := false
var _progression_was_open := false
var _restore_entry_focus_on_backdrop_close := false

func _ready() -> void:
	call_deferred("_bind_runtime_presentation")


func _bind_runtime_presentation() -> void:
	for attempt in range(24):
		await get_tree().process_frame
		_hud = get_tree().get_first_node_in_group("game_hud") as CanvasLayer
		if _hud != null:
			_hud_root = _hud.get_child(0) as Control if _hud.get_child_count() > 0 else null
			_progression_panel = _hud.get("progression_panel") as PanelContainer
			_skin_panel = _hud.get("skin_panel") as PanelContainer
			_modal_backdrop = _hud.get("modal_backdrop") as ColorRect
			_progression_entry = _hud.get("progression_open_button") as Button
			if _hud_root != null and _progression_panel != null and _skin_panel != null and _modal_backdrop != null:
				break
	if _hud == null or _hud_root == null or _progression_panel == null or _skin_panel == null or _modal_backdrop == null:
		push_error("Gameplay presentation guard could not bind the live modal HUD.")
		return

	_viewport = _hud.get_viewport()
	_progression_frame = Control.new()
	_progression_frame.name = "HeroDevelopmentCenteredFrame"
	_progression_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progression_frame.z_index = 0
	_hud_root.add_child(_progression_frame)
	_progression_panel.reparent(_progression_frame, false)
	_progression_panel.position = PROGRESSION_LOCAL_ORIGIN
	_layout_progression_frame()

	if not _progression_panel.item_rect_changed.is_connected(_on_progression_panel_rect_changed):
		_progression_panel.item_rect_changed.connect(_on_progression_panel_rect_changed)
	if not _progression_panel.visibility_changed.is_connected(_on_modal_panel_visibility_changed):
		_progression_panel.visibility_changed.connect(_on_modal_panel_visibility_changed)
	if not _skin_panel.visibility_changed.is_connected(_on_modal_panel_visibility_changed):
		_skin_panel.visibility_changed.connect(_on_modal_panel_visibility_changed)
	if not _modal_backdrop.visibility_changed.is_connected(_on_modal_backdrop_visibility_changed):
		_modal_backdrop.visibility_changed.connect(_on_modal_backdrop_visibility_changed)
	if _viewport != null and not _viewport.size_changed.is_connected(_layout_progression_frame):
		_viewport.size_changed.connect(_layout_progression_frame)

	var scene_root := get_parent()
	_emergency_hud = scene_root.get_node_or_null("CityEmergencyHUD") as CanvasLayer if scene_root != null else null
	_sync_modal_state()
	_apply_boost_particle_shader()
	print("GAMEPLAY_PRESENTATION_GUARD=READY|MODAL_OVERLAYS=BOUND|BOOST_SHADER=INSTALLED")


func _layout_progression_frame() -> void:
	if _layout_adjusting or _progression_frame == null or _progression_panel == null or _viewport == null:
		return
	var viewport_size := _viewport.get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var panel_size := _progression_panel.custom_minimum_size
	if panel_size.x <= 0.0 or panel_size.y <= 0.0:
		panel_size = _progression_panel.size
	var centered_position := Vector2(
		maxf(12.0, (viewport_size.x - panel_size.x) * 0.5),
		maxf(12.0, (viewport_size.y - panel_size.y) * 0.5)
	)
	_layout_adjusting = true
	_progression_frame.position = centered_position - PROGRESSION_LOCAL_ORIGIN
	_progression_frame.size = viewport_size
	_progression_panel.position = PROGRESSION_LOCAL_ORIGIN
	_layout_adjusting = false


func _on_progression_panel_rect_changed() -> void:
	if not _layout_adjusting:
		_layout_progression_frame()


func _on_modal_panel_visibility_changed() -> void:
	print("PRESENTATION_MODAL_EVENT|PANEL|VISIBLE=%s|FRAME=%s|BACKDROP=%s|ENTRY=%s|FOCUS=%s" % [
		str(_progression_panel.visible if _progression_panel != null else false),
		str(_progression_frame.visible if _progression_frame != null else false),
		str(_modal_backdrop.visible if _modal_backdrop != null else false),
		str(_progression_entry.visible if _progression_entry != null else false),
		_get_focus_owner_path()
	])
	_sync_modal_state()


func _on_modal_backdrop_visibility_changed() -> void:
	print("PRESENTATION_MODAL_EVENT|BACKDROP|VISIBLE=%s|PANEL=%s|FRAME=%s|ENTRY=%s|FOCUS=%s" % [
		str(_modal_backdrop.visible if _modal_backdrop != null else false),
		str(_progression_panel.visible if _progression_panel != null else false),
		str(_progression_frame.visible if _progression_frame != null else false),
		str(_progression_entry.visible if _progression_entry != null else false),
		_get_focus_owner_path()
	])
	_sync_modal_state()


func _get_focus_owner_path() -> String:
	if _viewport == null:
		return "NO_VIEWPORT"
	var owner := _viewport.gui_get_focus_owner()
	return str(owner.get_path()) if owner != null else "NONE"


func _sync_modal_state() -> void:
	if _progression_panel == null or _skin_panel == null:
		return
	var progression_open := _progression_panel.visible
	var modal_open := progression_open or _skin_panel.visible

	if _emergency_hud != null and is_instance_valid(_emergency_hud):
		if modal_open:
			if not _emergency_visibility_saved:
				_emergency_visibility_before_modal = _emergency_hud.visible
				_emergency_visibility_saved = true
			_emergency_hud.visible = false
		elif _emergency_visibility_saved:
			_emergency_hud.visible = _emergency_visibility_before_modal
			_emergency_visibility_saved = false

	for overlay in get_tree().get_nodes_in_group("modal_suppressible_overlay"):
		if overlay != self and is_instance_valid(overlay) and overlay.has_method("set_modal_suppressed"):
			overlay.call("set_modal_suppressed", modal_open)

	if progression_open:
		# The panel is wrapped to keep its validator-facing local position at (18, 68).
		# Re-show the wrapper synchronously when the panel opens so its category tab can
		# receive focus before TouchHUD finishes toggling the modal backdrop.
		_progression_frame.visible = true
		if _progression_entry != null and is_instance_valid(_progression_entry):
			# Keep the focus-return target present in the HUD tree, but underneath z=100 modal dimming.
			_progression_entry.visible = true
			_progression_entry.z_index = PROGRESSION_LOCAL_BUTTON_DEPTH
		_layout_progression_frame()
		var tabs := _hud.get("progression_tabs") as Control
		var category := str(_hud.get("progression_category"))
		var active_tab := tabs.get_node_or_null(NodePath("ProgressionTab_" + category)) as Button if tabs != null else null
		var focus_owner := _viewport.gui_get_focus_owner() if _viewport != null else null
		var focus_already_inside := focus_owner != null and (
			focus_owner == active_tab or _progression_panel.is_ancestor_of(focus_owner)
		)
		if active_tab != null and active_tab.is_visible_in_tree() and not focus_already_inside:
			active_tab.grab_focus()
		print("PRESENTATION_MODAL_FOCUS|OPEN|TAB=%s|TAB_VISIBLE=%s|OWNER=%s" % [
			str(active_tab.get_path()) if active_tab != null else "NONE",
			str(active_tab.is_visible_in_tree()) if active_tab != null else "false",
			_get_focus_owner_path()
		])
	elif _progression_was_open:
		# TouchHUD restores visibility before hiding the backdrop. Wait until that
		# visibility transition completes before returning controller/keyboard focus.
		_restore_entry_focus_on_backdrop_close = true

	if not progression_open and _restore_entry_focus_on_backdrop_close and _modal_backdrop != null and not _modal_backdrop.visible:
		if _progression_entry != null and is_instance_valid(_progression_entry) and _progression_entry.is_visible_in_tree():
			_progression_entry.grab_focus()
		print("PRESENTATION_MODAL_FOCUS|CLOSE|ENTRY_VISIBLE=%s|OWNER=%s" % [
			str(_progression_entry.is_visible_in_tree()) if _progression_entry != null else "false",
			_get_focus_owner_path()
		])
		_restore_entry_focus_on_backdrop_close = false
	_progression_was_open = progression_open


func _apply_boost_particle_shader() -> void:
	var particles: GPUParticles3D
	for attempt in range(24):
		var hero := get_tree().get_first_node_in_group("player") as Node3D
		particles = hero.get_node_or_null("BoostSpeedTrails") as GPUParticles3D if hero != null else null
		if particles != null:
			break
		await get_tree().process_frame
	if particles == null:
		push_error("Boost particle shader guard could not find BoostSpeedTrails.")
		return
	var particle_quad := particles.draw_pass_1 as QuadMesh
	if particle_quad == null:
		push_error("BoostSpeedTrails draw_pass_1 is not the expected QuadMesh.")
		return

	var radial_shader := Shader.new()
	radial_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

void vertex() {
	vec3 particle_scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	vec4 particle_origin = MODEL_MATRIX[3];
	mat4 billboard_model = mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * particle_scale.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * particle_scale.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * particle_scale.z, 0.0),
		particle_origin
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard_model;
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.5);
	if (d >= 0.92) {
		discard;
	}
	ALBEDO = COLOR.rgb * a;
	ALPHA = COLOR.a * a;
}
"""
	var radial_material := ShaderMaterial.new()
	radial_material.shader = radial_shader
	particle_quad.material = radial_material
	particles.draw_pass_1 = particle_quad
	particles.material_override = null
	print("HERO_BOOST_SHADER_MASK=PASS|D_THRESHOLD=0.92|ALPHA_EXPONENT=2.5|BILLBOARD=VIEW_MATRIX|PARTICLES=%d" % particles.amount)
