extends Node
## Sizes the world-map CanvasLayer panel explicitly; it has no Control parent to size it.
## Reflows the same panel on Fold/phone orientation and viewport-size changes.

const MAX_PANEL_WIDTH := 620.0
const MAX_PANEL_HEIGHT := 560.0
const SCREEN_MARGIN := 16.0

var _viewport: Viewport
var _panel: PanelContainer
var _column: VBoxContainer
var _map_label: Label
var _waypoint_scroll: ScrollContainer

func _ready() -> void:
	call_deferred("_resolve_map")

func _resolve_map() -> void:
	for attempt in range(12):
		await get_tree().process_frame
		var hub := get_tree().get_first_node_in_group("city_world")
		if hub == null:
			continue
		_map_label = hub.get("map_label") as Label
		if _map_label == null:
			continue
		_column = _map_label.get_parent() as VBoxContainer
		if _column == null:
			continue
		_panel = _column.get_parent() as PanelContainer
		if _panel == null or _panel.get_parent() != hub.get("map_layer"):
			continue
		_viewport = hub.get_viewport()
		for child in _column.get_children():
			if child is ScrollContainer:
				_waypoint_scroll = child as ScrollContainer
				break
		if _viewport != null:
			_viewport.size_changed.connect(_on_viewport_size_changed)
			_refresh_layout()
			return
	push_error("Field-map layout could not resolve the live map hierarchy after world initialization.")

func _on_viewport_size_changed() -> void:
	call_deferred("_refresh_layout")

func _refresh_layout() -> void:
	if _viewport == null or _panel == null or _column == null or _map_label == null:
		return
	var viewport_size := _viewport.get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		push_warning("Field-map layout deferred because the viewport has no drawable size.")
		return

	var panel_width := minf(MAX_PANEL_WIDTH, maxf(1.0, viewport_size.x - SCREEN_MARGIN * 2.0))
	var panel_height := minf(MAX_PANEL_HEIGHT, maxf(180.0, viewport_size.y - SCREEN_MARGIN * 2.0))
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0
	_panel.position = Vector2(SCREEN_MARGIN, SCREEN_MARGIN)
	_panel.custom_minimum_size = Vector2(panel_width, panel_height)
	_panel.size = Vector2(panel_width, panel_height)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var label_height := clampf(panel_height * 0.34, 100.0, 210.0)
	_map_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_label.custom_minimum_size = Vector2(maxf(80.0, panel_width - 24.0), label_height)
	_map_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if _waypoint_scroll != null:
		var scroll_height := clampf(panel_height - label_height - 130.0, 64.0, 180.0)
		_waypoint_scroll.custom_minimum_size = Vector2(maxf(80.0, panel_width - 24.0), scroll_height)
		_waypoint_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_waypoint_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	await get_tree().process_frame
	var rect := _panel.get_global_rect()
	var passed := rect.size.x > 0.0 and rect.size.y > 0.0
	passed = passed and rect.position.x >= -1.0 and rect.position.y >= -1.0
	passed = passed and rect.end.x <= viewport_size.x + 1.0 and rect.end.y <= viewport_size.y + 1.0
	passed = passed and _waypoint_scroll != null and _waypoint_scroll.custom_minimum_size.y > 0.0
	print("FIELD_MAP_LAYOUT=%s|VIEWPORT=%s|PANEL=%s|SCROLL=%s" % [
		"PASS" if passed else "FAIL",
		str(viewport_size),
		str(rect),
		str(_waypoint_scroll.custom_minimum_size if _waypoint_scroll != null else Vector2.ZERO)
	])
	if not passed:
		push_error("Field-map panel failed its explicit viewport layout check.")
