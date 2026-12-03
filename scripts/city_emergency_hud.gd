extends CanvasLayer
## Compact responsive touch entry point for the city emergency response loop.

var _panel: PanelContainer
var _button: Button
var _status: Label
var _refresh_remaining := 0.0
var _last_layout_size := Vector2.ZERO

func _ready() -> void:
	layer = 12
	var root := Control.new()
	root.name = "CityEmergencyHUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	_panel.name = "CityEmergencyPanel"
	# A CanvasLayer child defaults can otherwise inherit a full-viewport anchor rectangle.
	# Pin the panel to the top-left origin before applying its measured compact layout.
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_panel)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	column.add_theme_constant_override("separation", 4)
	_panel.add_child(column)
	_button = Button.new()
	_button.name = "StartCityResponse"
	_button.text = "START CITY RESPONSE"
	_button.custom_minimum_size = Vector2(0.0, 46.0)
	_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button.add_theme_font_size_override("font_size", 15)
	_button.tooltip_text = "Rescue civilians and clear three hostile waves"
	_button.focus_mode = Control.FOCUS_ALL
	_button.pressed.connect(_on_response_pressed)
	column.add_child(_button)
	_status = Label.new()
	_status.name = "CityResponseStatus"
	_status.text = "RESCUE CIVILIANS  //  CLEAR THREE WAVES"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.72, 0.91, 1.0))
	_status.custom_minimum_size = Vector2(0.0, 28.0)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(_status)
	var viewport := get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_refresh_layout):
		viewport.size_changed.connect(_refresh_layout)
	_refresh_layout()
	_refresh_director_state()

func _process(delta: float) -> void:
	_refresh_remaining -= delta
	if _refresh_remaining <= 0.0:
		_refresh_remaining = 0.22
		_refresh_director_state()

func _refresh_layout() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size == _last_layout_size:
		return
	_last_layout_size = viewport_size
	var panel_width := minf(324.0, maxf(180.0, viewport_size.x - 20.0))
	_panel.position = Vector2((viewport_size.x - panel_width) * 0.5, 12.0)
	_panel.size = Vector2(panel_width, 92.0)
	_panel.custom_minimum_size = Vector2(panel_width, 92.0)

func _refresh_director_state() -> void:
	if _button == null or _status == null:
		return
	var director := get_tree().get_first_node_in_group("city_emergency_director")
	if director == null:
		_button.disabled = true
		_button.text = "CITY RESPONSE UNAVAILABLE"
		_status.text = "MERIDIAN EMERGENCY NETWORK OFFLINE"
		return
	_button.text = str(director.call("get_action_label"))
	_button.disabled = not bool(director.call("can_accept"))
	_status.text = str(director.call("get_status_text"))

func _on_response_pressed() -> void:
	var director := get_tree().get_first_node_in_group("city_emergency_director")
	if director == null:
		return
	if bool(director.call("accept_next_event")):
		_status.text = str(director.call("get_status_text"))
	_refresh_director_state()

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.035, 0.064, 0.92)
	style.border_color = Color(0.16, 0.72, 0.92, 0.92)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style
