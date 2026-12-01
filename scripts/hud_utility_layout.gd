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
	var upgrades_button := buttons_by_label.get(PERSISTENT_UPGRADE_ACTION) as Button
	var upgrades_pinned := upgrades_button != null and upgrades_button.get_parent() == hud_root
	if upgrades_pinned:
		upgrades_button.anchor_left = 1.0
		upgrades_button.anchor_right = 1.0
		upgrades_button.anchor_top = 0.0
		upgrades_button.anchor_bottom = 0.0
		upgrades_button.position = Vector2(-MENU_TOGGLE_WIDTH * 2.0 - 26.0, 16.0)
		upgrades_button.size = Vector2(MENU_TOGGLE_WIDTH, 48.0)
		upgrades_button.custom_minimum_size = Vector2(MENU_TOGGLE_WIDTH, 48.0)
		upgrades_button.z_index = 21
		upgrades_button.focus_mode = Control.FOCUS_ALL

	var viewport_size := hud_root.get_viewport_rect().size
	var menu_height := clampf(viewport_size.y - 88.0, 180.0, 520.0)
	menu_panel = PanelContainer.new()
	menu_panel.name = "GameplayUtilityMenuPanel"
	menu_panel.anchor_left = 1.0
	menu_panel.anchor_right = 1.0
	menu_panel.anchor_top = 0.0
	menu_panel.anchor_bottom = 0.0
	menu_panel.position = Vector2(-MENU_WIDTH - 12.0, 68.0)
	menu_panel.custom_minimum_size = Vector2(MENU_WIDTH, menu_height)
	menu_panel.visible = false
	menu_panel.z_index = 20
	hud_root.add_child(menu_panel)

	var scroll := ScrollContainer.new()
	scroll.name = "UtilityMenuScroll"
	scroll.custom_minimum_size = Vector2(MENU_WIDTH - 18.0, menu_height - 16.0)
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
		button.custom_minimum_size = Vector2(MENU_WIDTH - 34.0, 46.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_list.add_child(button)
		button.pressed.connect(_close_menu)
		moved_count += 1

	menu_toggle = Button.new()
	menu_toggle.name = "GameplayUtilityMenuToggle"
	menu_toggle.text = "MENU"
	menu_toggle.size = Vector2(MENU_TOGGLE_WIDTH, 48.0)
	menu_toggle.custom_minimum_size = Vector2(MENU_TOGGLE_WIDTH, 48.0)
	menu_toggle.anchor_left = 1.0
	menu_toggle.anchor_right = 1.0
	menu_toggle.anchor_top = 0.0
	menu_toggle.anchor_bottom = 0.0
	menu_toggle.position = Vector2(-MENU_TOGGLE_WIDTH - 18.0, 16.0)
	menu_toggle.z_index = 21
	menu_toggle.focus_mode = Control.FOCUS_ALL
	menu_toggle.tooltip_text = "Open world, save, progression and capture actions"
	hud_root.add_child(menu_toggle)
	hud.call("_configure_touch_feedback", menu_toggle)
	menu_toggle.pressed.connect(_toggle_menu)

	var upgrades_focus_ready := upgrades_pinned and upgrades_button.is_inside_tree() and upgrades_button.is_visible_in_tree() and upgrades_button.focus_mode == Control.FOCUS_ALL
	var passed := missing_actions.is_empty() and moved_count == REQUIRED_UTILITY_ACTIONS.size()
	passed = passed and upgrades_focus_ready and menu_panel != null and not menu_panel.visible and menu_toggle.is_inside_tree()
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
