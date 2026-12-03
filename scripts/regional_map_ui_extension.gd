extends Node
## Adds the extra discovery-only waypoints to the existing HUD list without changing its stable three-anchor API.

const POLL_INTERVAL_SECONDS := 0.30

var _travel: Node
var _poll_remaining := 0.0

func _ready() -> void:
	_travel = get_parent()
	set_process(true)

func _process(delta: float) -> void:
	_poll_remaining -= maxf(delta, 0.0)
	if _poll_remaining > 0.0:
		return
	_poll_remaining = POLL_INTERVAL_SECONDS
	if _travel == null or not is_instance_valid(_travel) or not _travel.has_method("get_region_exploration_points"):
		return
	if _travel.has_method("is_home_region") and bool(_travel.call("is_home_region")):
		return
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud == null or not is_instance_valid(hud):
		return
	var list_value: Variant = hud.get("regional_map_list")
	if not list_value is VBoxContainer:
		return
	var map_list := list_value as VBoxContainer
	var points_value: Variant = _travel.call("get_region_exploration_points")
	if not points_value is Array:
		return
	var points: Array = points_value
	for index in range(3, points.size()):
		var point_value: Variant = points[index]
		if typeof(point_value) != TYPE_DICTIONARY:
			continue
		var point: Dictionary = point_value
		var point_id := str(point.get("id", ""))
		if point_id.is_empty():
			continue
		var button_name := "RegionalDiscovery_" + point_id
		var existing := map_list.get_node_or_null(button_name)
		if existing != null and not existing.is_queued_for_deletion():
			continue
		var point_name := str(point.get("name", "Waypoint"))
		var point_position: Vector3 = point.get("position", Vector3.ZERO)
		var point_button := Button.new()
		point_button.name = button_name
		var state_label := "FOUND" if bool(point.get("discovered", false)) else "UNSCANNED"
		point_button.text = "%s  •  SET WAYPOINT  •  %s" % [state_label, point_name.to_upper()]
		point_button.tooltip_text = str(point.get("description", "Regional discovery waypoint."))
		point_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		point_button.pressed.connect(_on_discovery_pressed.bind(hud, point_name, point_position))
		map_list.add_child(point_button)

func _on_discovery_pressed(hud: Node, point_name: String, point_position: Vector3) -> void:
	if hud != null and is_instance_valid(hud) and hud.has_method("_set_region_waypoint"):
		hud.call("_set_region_waypoint", point_name, point_position)
	elif _travel != null and is_instance_valid(_travel):
		_travel.call("set_waypoint", point_name, point_position)
