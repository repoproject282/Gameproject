extends Node
## Moves non-combat utility shortcuts into one collapsible HUD menu.
## Keeps movement/combat controls and the progression focus target accessible.

const REQUIRED_UTILITY_ACTIONS: Array[String] = [
	"MAP",
	"PULSE",
	"INCIDENT",
	"GLOBAL TRAVEL",
	"SIDE CONTRACT",
	"HERO SKINS",
	"SAVE GAME",
	"LOAD GAME",
	"SCREENSHOT",
	"QA / SELF-TEST"
]
const PERSISTENT_UPGRADE_ACTION := "HERO UPGRADES"
const MENU_WIDTH := 220.0
const MENU_TOGGLE_WIDTH := 126.0
const MIN_MENU_WIDTH := 168.0

var _menu_width := MENU_WIDTH
var _toggle_width := MENU_TOGGLE_WIDTH
var _hud_root: Control
var _upgrades_button: Button
var _viewport: Viewport
var menu_panel: PanelContainer
var menu_toggle: Button

func _ready() -> void:
	call_deferred("_install_utility_menu")

func _install_utility_menu() -> void:
	var hud: CanvasLayer
	for attempt in range(12):
		await get_tree().process_frame
		hud = get_tree().get_first_node_in_group("game_hud") as CanvasLayer
		if hud != null and hud.is_inside_tree():
			break
	if hud == null:
		push_error("HUD utility menu could not find the live game HUD.")
		return
	var hud_root := hud.get_child(0) as Control
	if hud_root == null:
		push_error("HUD utility menu could not resolve the HUD root Control.")
		return

	_hud_root = hud_root
	_viewport = hud.get_viewport()
	if _viewport != null and not _viewport.size_changed.is_connected(_on_viewport_size_changed):
		_viewport.size_changed.connect(_on_viewport_size_changed)
	_recalculate_dimensions()
	var buttons_by_label: Dictionary = {}
	for child in hud_root.get_children():
		var button := child as Button
		if button != null and (REQUIRED_UTILITY_ACTIONS.has(button.text) or button.text == PERSISTENT_UPGRADE_ACTION):
			buttons_by_label[button.text] = button
	var missing_actions: Array[String] = []
	for action_label in REQUIRED_UTILITY_ACTIONS:
		if not buttons_by_label.has(action_label):
			missing_actions.append(action_label)

	# Preserve the original node, parent and name because progression overlay
	# focus restoration targets this exact HUD button after the panel closes.
	_upgrades_button = buttons_by_label.get(PERSISTENT_UPGRADE_ACTION) as Button
	var upgrades_button := _upgrades_button
	var upgrades_pinned := upgrades_button != null and upgrades_button.get_parent() == hud_root
	if upgrades_pinned:
		upgrades_button.anchor_left = 1.0
		upgrades_button.anchor_right = 1.0
		upgrades_button.anchor_top = 0.0
		upgrades_button.anchor_bottom = 0.0
		upgrades_button.position = Vector2(-_toggle_width * 2.0 - 22.0, 12.0)
		upgrades_button.size = Vector2(_toggle_width, 46.0)
		upgrades_button.custom_minimum_size = Vector2(_toggle_width, 46.0)
		upgrades_button.z_index = 21
		upgrades_button.focus_mode = Control.FOCUS_ALL

	var viewport_size := hud_root.get_viewport_rect().size
	var menu_height := clampf(viewport_size.y - 76.0, 160.0, 520.0)
	menu_panel = PanelContainer.new()
	menu_panel.name = "GameplayUtilityMenuPanel"
	menu_panel.anchor_left = 1.0
	menu_panel.anchor_right = 1.0
	menu_panel.anchor_top = 0.0
	menu_panel.anchor_bottom = 0.0
	menu_panel.position = Vector2(-_menu_width - 10.0, 62.0)
	menu_panel.custom_minimum_size = Vector2(_menu_width, menu_height)
	menu_panel.visible = false
	menu_panel.z_index = 20
	hud_root.add_child(menu_panel)

	var scroll := ScrollContainer.new()
	scroll.name = "UtilityMenuScroll"
	scroll.custom_minimum_size = Vector2(_menu_width - 16.0, menu_height - 14.0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_panel.add_child(scroll)
	var action_list := VBoxContainer.new()
	action_list.name = "UtilityMenuActions"
	action_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(action_list)

	var moved_count := 0
	for action_label in REQUIRED_UTILITY_ACTIONS:
		if not buttons_by_label.has(action_label):
			continue
		var button := buttons_by_label[action_label] as Button
		var original_parent := button.get_parent()
		if original_parent == null:
			continue
		original_parent.remove_child(button)
		button.name = "UtilityAction_" + action_label.replace(" ", "_").replace("/", "_")
		button.anchor_left = 0.0
		button.anchor_right = 0.0
		button.anchor_top = 0.0
		button.anchor_bottom = 0.0
		button.position = Vector2.ZERO
		button.custom_minimum_size = Vector2(_menu_width - 30.0, 48.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_list.add_child(button)
		button.pressed.connect(_close_menu)
		moved_count += 1

	menu_toggle = Button.new()
	menu_toggle.name = "GameplayUtilityMenuToggle"
	menu_toggle.text = "MENU"
	menu_toggle.size = Vector2(_toggle_width, 46.0)
	menu_toggle.custom_minimum_size = Vector2(_toggle_width, 46.0)
	menu_toggle.anchor_left = 1.0
	menu_toggle.anchor_right = 1.0
	menu_toggle.anchor_top = 0.0
	menu_toggle.anchor_bottom = 0.0
	menu_toggle.position = Vector2(-_toggle_width - 14.0, 12.0)
	menu_toggle.z_index = 21
	menu_toggle.focus_mode = Control.FOCUS_ALL
	menu_toggle.tooltip_text = "Open world, save, progression and capture actions"
	hud_root.add_child(menu_toggle)
	hud.call("_configure_touch_feedback", menu_toggle)
	menu_toggle.pressed.connect(_toggle_menu)

	var menu_focus_ready := menu_toggle.focus_mode == Control.FOCUS_ALL and action_list.get_child_count() == REQUIRED_UTILITY_ACTIONS.size()
	if menu_focus_ready and action_list.get_child_count() > 0:
		var first_action := action_list.get_child(0) as Control
		menu_focus_ready = first_action != null and first_action.focus_mode == Control.FOCUS_ALL
	var upgrades_focus_ready := upgrades_pinned and upgrades_button.is_inside_tree() and upgrades_button.is_visible_in_tree() and upgrades_button.focus_mode == Control.FOCUS_ALL
	var passed := missing_actions.is_empty() and moved_count == REQUIRED_UTILITY_ACTIONS.size()
	passed = passed and upgrades_focus_ready and menu_focus_ready and menu_panel != null and not menu_panel.visible and menu_toggle.is_inside_tree()
	print("HUD_UTILITY_MENU_LAYOUT=%s|MOVED=%d|EXPECTED=%d|UPGRADES_PINNED=%s|MISSING=%s|DEFAULT_HIDDEN=%s" % [
		"PASS" if passed else "FAIL",
		moved_count,
		REQUIRED_UTILITY_ACTIONS.size(),
		"PASS" if upgrades_focus_ready else "FAIL",
		",".join(missing_actions),
		str(not menu_panel.visible)
	])
	if not passed:
		push_error("HUD utility menu layout or progression focus target validation failed.")

func _recalculate_dimensions() -> void:
	if _hud_root == null:
		return
	var viewport_size := _hud_root.get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	# Keep utility controls thumb-sized on Fold cover display while reclaiming space on the unfolded screen.
	_toggle_width = clampf(viewport_size.x * 0.27, 88.0, MENU_TOGGLE_WIDTH)
	_menu_width = clampf(viewport_size.x * 0.50, MIN_MENU_WIDTH, MENU_WIDTH)
	if _viewport != null and _viewport.size_changed.is_connected(_on_viewport_size_changed):
		_relayout_controls()

func _on_viewport_size_changed() -> void:
	call_deferred("_recalculate_dimensions")

func _relayout_controls() -> void:
	if menu_panel == null or not is_instance_valid(menu_panel) or menu_toggle == null or not is_instance_valid(menu_toggle):
		return
	var viewport_size := _hud_root.get_viewport_rect().size
	var menu_height := clampf(viewport_size.y - 76.0, 160.0, 520.0)
	menu_panel.position = Vector2(-_menu_width - 10.0, 62.0)
	menu_panel.custom_minimum_size = Vector2(_menu_width, menu_height)
	var scroll := menu_panel.get_node_or_null("UtilityMenuScroll") as ScrollContainer
	if scroll != null:
		scroll.custom_minimum_size = Vector2(_menu_width - 16.0, menu_height - 14.0)
	var action_list := scroll.get_node_or_null("UtilityMenuActions") as VBoxContainer if scroll != null else null
	if action_list != null:
		for child in action_list.get_children():
			if child is Button:
				(child as Button).custom_minimum_size.x = _menu_width - 30.0
	menu_toggle.position = Vector2(-_toggle_width - 14.0, 12.0)
	menu_toggle.custom_minimum_size = Vector2(_toggle_width, 46.0)
	menu_toggle.size = Vector2(_toggle_width, 46.0)
	var upgrades_button := _upgrades_button
	if upgrades_button != null:
		upgrades_button.position = Vector2(-_toggle_width * 2.0 - 22.0, 12.0)
		upgrades_button.custom_minimum_size = Vector2(_toggle_width, 46.0)
		upgrades_button.size = Vector2(_toggle_width, 46.0)
	print("HUD_UTILITY_MENU_REFLOW=PASS|VIEWPORT=%s|MENU_WIDTH=%.1f|TOGGLE_WIDTH=%.1f" % [str(viewport_size), _menu_width, _toggle_width])

func _toggle_menu() -> void:
	if menu_panel == null or menu_toggle == null:
		return
	menu_panel.visible = not menu_panel.visible
	menu_toggle.text = "CLOSE" if menu_panel.visible else "MENU"

func _close_menu() -> void:
	if menu_panel != null:
		menu_panel.visible = false
	if menu_toggle != null:
		menu_toggle.text = "MENU"
