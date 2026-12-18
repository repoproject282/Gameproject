extends CanvasLayer

const SelfTest = preload("res://src/qa/in_game_self_test.gd")
const SaveManager = preload("res://scripts/save_manager.gd")

const GAME_SAVE_PATH := "user://meridian_game_save.json"
const AUTOSAVE_INTERVAL := 60.0
const SKILL_TREES := [
	{"name":"FLIGHT", "skills":[
		{"id":"flight_speed", "name":"AERODYNAMIC FRAME", "effect":"Flight speed +6%", "stat":"flight_speed", "multiplier":1.06},
		{"id":"flight_control", "prerequisite":"flight_speed", "name":"VECTOR CONTROL", "effect":"Flight acceleration +8%", "stat":"flight_acceleration", "multiplier":1.08},
		{"id":"vertical_lift", "prerequisite":"flight_control", "name":"VERTICAL LIFT", "effect":"Vertical speed +10%", "stat":"flight_vertical_speed", "multiplier":1.10}
	]},
	{"name":"COMBAT", "skills":[
		{"id":"pulse_amplifier", "name":"PULSE AMPLIFIER", "effect":"Power damage +10%", "stat":"power_damage", "multiplier":1.10},
		{"id":"impact_radius", "prerequisite":"pulse_amplifier", "name":"WIDE IMPACT", "effect":"Power radius +12%", "stat":"power_radius", "multiplier":1.12},
		{"id":"rapid_approach", "prerequisite":"impact_radius", "name":"RAPID APPROACH", "effect":"Ground speed +4%", "stat":"ground_speed", "multiplier":1.04}
	]},
	{"name":"RESILIENCE", "skills":[
		{"id":"air_brakes", "name":"AIR BRAKES", "effect":"Flight brake strength +12%", "stat":"flight_brake_drag", "multiplier":1.12},
		{"id":"stable_hover", "prerequisite":"air_brakes", "name":"STABLE HOVER", "effect":"Hover control +10%", "stat":"flight_vertical_drag", "multiplier":1.10},
		{"id":"grounding", "prerequisite":"stable_hover", "name":"GROUNDED STANCE", "effect":"Ground stopping +8%", "stat":"ground_deceleration", "multiplier":1.08}
	]}
]
const SUIT_MODS := [
	{"id":"kinetic_weave", "name":"KINETIC WEAVE", "description":"Ground speed and acceleration", "stats":{"ground_speed":1.08,"acceleration":1.06}},
	{"id":"aerial_capacitor", "name":"AERIAL CAPACITOR", "description":"Flight speed and boost output", "stats":{"flight_speed":1.10,"boost_multiplier":1.08}},
	{"id":"impact_reactor", "name":"IMPACT REACTOR", "description":"Power damage and radius", "stats":{"power_damage":1.12,"power_radius":1.08}}
]
static func get_skin_rarity_color(rarity: String) -> Color:
	match rarity.strip_edges().to_lower():
		"starter":
			return Color(0.66, 0.73, 0.82)
		"rare":
			return Color(0.28, 0.68, 1.0)
		"epic":
			return Color(0.76, 0.42, 1.0)
		"legendary":
			return Color(1.0, 0.66, 0.20)
		"mythic":
			return Color(0.98, 0.34, 0.88)
		"transcendent":
			return Color(0.28, 0.94, 0.84)
		_:
			return Color(0.78, 0.84, 0.92)

var status_label: Label
var capture_notice := ""
var capture_notice_time := 0.0
var skin_panel: PanelContainer
var skin_list: VBoxContainer
var skin_catalog_filters: HBoxContainer
var skin_catalog_count_label: Label
var skin_catalog_search_input: LineEdit
var skin_catalog_filter := "ALL"
var skin_catalog_search := ""
var skin_preview_viewport: SubViewport
var skin_preview_model: Node3D
var skin_preview_label: Label
var skin_preview_zoom_label: Label
var skin_preview_zoom: float = 1.0
var skin_preview_touch_points: Dictionary = {}
var skin_preview_pinch_distance: float = 0.0
var skin_preview_orbit_pause_timer: float = 0.0
var progression_panel: PanelContainer
var progression_list: VBoxContainer
var progression_tabs: HBoxContainer
var progression_summary: Label
var progression_effects_label: Label
var progression_category := "FLIGHT"
var progression_status: Label
var progression_open_button: Button
var progression_skill_points := 3
var unlocked_skill_ids: Array[String] = []
var equipped_suit_mod := ""
var progression_base_stats: Dictionary = {}
var progression_stats_cached := false
var autosave_timer := 0.0
var last_rewarded_mission_count := 0
var last_rewarded_side_mission_count := 0
var global_travel_panel: PanelContainer
var global_travel_list: VBoxContainer
var regional_map_panel: PanelContainer
var regional_map_status: Label
var regional_map_list: VBoxContainer
var campaign_panel: PanelContainer
var campaign_title_label: Label
var campaign_subtitle_label: Label
var campaign_dialogue_label: Label
var campaign_continue_button: Button
var campaign_cutscene_lines: Array[String] = []
var campaign_cutscene_index := 0
var hud_root: Control
var modal_backdrop: ColorRect
var modal_saved_visibility: Dictionary = {}

func _ready() -> void:
	add_to_group("game_hud")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root = root
	add_child(root)
	modal_backdrop = ColorRect.new()
	modal_backdrop.name = "MenuModalBackdrop"
	modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.008, 0.014, 0.026, 0.86)
	modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_backdrop.visible = false
	root.add_child(modal_backdrop)
	_button(root, "↑", "move_forward", Vector2(86, -174), true, Vector2(62, 62))
	_button(root, "↓", "move_back", Vector2(86, -104), true, Vector2(62, 62))
	_button(root, "JUMP", "jump", Vector2(156, -174), true, Vector2(62, 62))
	_button(root, "←", "move_left", Vector2(16, -104), true, Vector2(62, 62))
	_button(root, "→", "move_right", Vector2(156, -104), true, Vector2(62, 62))
	_button(root, "FLIGHT", "flight_toggle", Vector2(-112, -250), false, Vector2(104, 58))
	_button(root, "UP", "ascend", Vector2(-112, -184), false, Vector2(82, 58))
	_button(root, "DOWN", "descend", Vector2(-112, -118), false, Vector2(82, 58))
	_button(root, "BOOST", "boost", Vector2(-204, -118), false, Vector2(82, 58))
	_button(root, "BRAKE", "flight_brake", Vector2(-20, -250), false, Vector2(82, 58))
	_button(root, "□ COMBO", "punch", Vector2(-204, -184), false, Vector2(92, 58))
	_button(root, "△ HEAVY", "heavy_attack", Vector2(-204, -316), false, Vector2(92, 58))
	_button(root, "○ SWEEP", "power", Vector2(-204, -250), false, Vector2(92, 58))
	_button(root, "DODGE", "dodge", Vector2(-112, -316), false, Vector2(82, 58))
	_button(root, "PARRY", "parry", Vector2(-20, -316), false, Vector2(82, 58))
	_button(root, "SLAM", "air_slam", Vector2(-204, -382), false, Vector2(82, 58))
	_button(root, "RAGE", "rage_finisher", Vector2(-112, -382), false, Vector2(82, 58))
	_button(root, "ABILITY", "ability_cycle", Vector2(-20, -382), false, Vector2(82, 58))
	_button(root, "USE POWER", "activate_ability", Vector2(-20, -184), false, Vector2(92, 58))
	var status_panel := Panel.new()
	status_panel.name = "GameplayStatusPanel"
	status_panel.position = Vector2(12.0, 12.0)
	status_panel.clip_contents = true
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status_style := StyleBoxFlat.new()
	status_style.bg_color = Color(0.008, 0.016, 0.030, 0.92)
	status_style.border_color = Color(0.16, 0.62, 0.86, 0.82)
	status_style.set_border_width_all(1)
	status_style.set_corner_radius_all(6)
	status_panel.add_theme_stylebox_override("panel", status_style)
	root.add_child(status_panel)
	status_label = Label.new()
	status_label.name = "GameplayStatusText"
	status_label.position = Vector2(8.0, 6.0)
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.clip_text = true
	status_panel.add_child(status_label)
	var status_viewport := get_viewport()
	if status_viewport != null and not status_viewport.size_changed.is_connected(_refresh_status_layout):
		status_viewport.size_changed.connect(_refresh_status_layout)
	_refresh_status_layout()
	_add_world_buttons(root)
	_add_global_travel_ui(root)
	_add_regional_map_ui(root)
	_add_campaign_ui(root)
	_add_skin_button(root)
	_add_capture_button(root)
	_add_qa_button(root)
	_add_progression_ui(root)
	var root_viewport: Viewport = get_viewport()
	if root_viewport != null and not root_viewport.size_changed.is_connected(_refresh_skin_preview_layout):
		root_viewport.size_changed.connect(_refresh_skin_preview_layout)
	_refresh_skin_preview_layout()
	_refresh_campaign_panel_layout()
	_cache_progression_base_stats()
	_load_game_profile(false)
	var campaign_node := get_tree().get_first_node_in_group("campaign_director")
	if campaign_node != null:
		if campaign_node.has_signal("cutscene_started"):
			var cutscene_callback := Callable(self, "_on_campaign_cutscene_started")
			if not campaign_node.is_connected("cutscene_started", cutscene_callback):
				campaign_node.connect("cutscene_started", cutscene_callback)
		var pending_cutscene: Variant = campaign_node.call("get_pending_cutscene")
		if typeof(pending_cutscene) == TYPE_DICTIONARY and not pending_cutscene.is_empty():
			_on_campaign_cutscene_started(pending_cutscene)
	var initial_city := get_tree().get_first_node_in_group("city_world")
	if initial_city != null:
		last_rewarded_mission_count = int(initial_city.get("completed_missions"))
	_refresh_progression_panel()

	# Keep a lightweight periodic checkpoint; file I/O happens only once per minute.
func _refresh_status_layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var panel_width := minf(460.0, maxf(180.0, viewport_size.x - 24.0))
	var panel_height := minf(150.0, maxf(84.0, viewport_size.y * 0.18))
	var panel := get_node_or_null("GameplayStatusPanel") as Panel
	if panel == null or status_label == null:
		return
	panel.size = Vector2(panel_width, panel_height)
	status_label.size = Vector2(panel_width - 16.0, panel_height - 12.0)

func _process(delta: float) -> void:
	autosave_timer += delta
	if autosave_timer >= AUTOSAVE_INTERVAL:
		autosave_timer = 0.0
		_save_game_profile(false)
	var reward_city := get_tree().get_first_node_in_group("city_world")
	if reward_city != null:
		_track_completed_missions(reward_city)
	var side_reward_system := get_tree().get_first_node_in_group("side_mission_spawner")
	if side_reward_system != null:
		_track_completed_side_contracts(side_reward_system)
	_update_skin_preview_orbit(delta)
	if capture_notice_time > 0.0:
		capture_notice_time = maxf(0.0, capture_notice_time - delta)
		status_label.text = capture_notice
		return
	var hero := get_tree().get_first_node_in_group("player")
	if hero and hero.has_method("get_hud_status"):
		status_label.text = hero.get_hud_status()
	else:
		status_label.text = "MERIDIAN DISTRICT"
	var city := get_tree().get_first_node_in_group("city_world") as Node3D
	if city != null and city.visible and city.has_method("get_navigation_text"):
		status_label.text += "\n" + str(city.call("get_navigation_text"))
	else:
		var travel_navigation := get_tree().get_first_node_in_group("global_travel_system")
		if travel_navigation != null and travel_navigation.has_method("get_navigation_text"):
			status_label.text += "\n" + str(travel_navigation.call("get_navigation_text"))
	var campaign_status := get_tree().get_first_node_in_group("campaign_director")
	if campaign_status != null:
		status_label.text += "\n" + str(campaign_status.call("get_campaign_status_text"))
	var side_status := get_tree().get_first_node_in_group("side_mission_spawner")
	if side_status != null:
		var side_text := str(side_status.call("get_active_status_text"))
		if not side_text.is_empty():
			status_label.text += "\n" + side_text

func _note_skin_preview_interaction() -> void:
	skin_preview_orbit_pause_timer = 1.5

func _update_skin_preview_orbit(delta: float) -> void:
	if skin_panel == null or not skin_panel.visible or skin_preview_model == null or not is_instance_valid(skin_preview_model):
		return
	if skin_preview_orbit_pause_timer > 0.0:
		skin_preview_orbit_pause_timer = maxf(0.0, skin_preview_orbit_pause_timer - delta)
		return
	skin_preview_model.rotation.y += delta * 0.48

func _clear_skin_preview_touch_state() -> void:
	skin_preview_touch_points.clear()
	skin_preview_pinch_distance = 0.0

func _add_world_buttons(parent: Control) -> void:
	_world_button(parent, "MAP", Vector2(-144, 132), _toggle_map)
	_world_button(parent, "PULSE", Vector2(-144, 182), _pulse_scan)
	_world_button(parent, "INCIDENT", Vector2(-144, 232), _accept_mission)
	_world_button(parent, "GLOBAL TRAVEL", Vector2(-144, 282), _toggle_global_travel_panel)
	_world_button(parent, "SIDE CONTRACT", Vector2(-144, 532), _accept_side_contract)

func _world_button(parent: Control, caption: String, offset: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.size = Vector2(126, 42)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.position = offset
	button.modulate = Color(0.48, 0.88, 1.0, 0.98)
	button.custom_minimum_size = Vector2(118, 46)
	button.add_theme_font_size_override("font_size", 16)
	button.tooltip_text = caption
	_configure_touch_feedback(button)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _toggle_map() -> void:
	var city := get_tree().get_first_node_in_group("city_world") as Node3D
	if city != null and city.visible:
		if regional_map_panel != null:
			regional_map_panel.visible = false
		if city.has_method("toggle_map"):
			city.call("toggle_map")
		return
	if regional_map_panel == null:
		return
	regional_map_panel.visible = not regional_map_panel.visible
	if regional_map_panel.visible:
		_refresh_regional_map_ui()

func _pulse_scan() -> void:
	var city := get_tree().get_first_node_in_group("city_world") as Node3D
	if city != null and city.visible:
		var count: int = city.call("pulse_scan")
		_show_capture_notice("PULSE SCAN: %d LANDMARKS FOUND" % count)
		return
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system != null and travel_system.has_method("pulse_scan"):
		var count: int = travel_system.call("pulse_scan")
		if regional_map_panel != null and regional_map_panel.visible:
			_refresh_regional_map_ui()
		_show_capture_notice("REGIONAL PULSE: %d NEW SITES FOUND" % count)
	else:
		_show_capture_notice("REGIONAL SCAN UNAVAILABLE")

func _accept_mission() -> void:
	var city := get_tree().get_first_node_in_group("city_world")
	if city:
		var accepted: bool = city.accept_next_mission()
		_show_capture_notice("INCIDENT ACCEPTED" if accepted else "COMPLETE CURRENT INCIDENT FIRST")


func _accept_side_contract() -> void:
	var side_system := get_tree().get_first_node_in_group("side_mission_spawner")
	if side_system == null:
		_show_capture_notice("SIDE CONTRACTS UNAVAILABLE")
		return
	var accepted: bool = side_system.call("accept_next_contract")
	_show_capture_notice("SIDE CONTRACT ACCEPTED" if accepted else "FINISH THE ACTIVE CONTRACT FIRST")


func _add_campaign_ui(parent: Control) -> void:
	campaign_panel = PanelContainer.new()
	campaign_panel.name = "CampaignCutscenePanel"
	campaign_panel.position = Vector2.ZERO
	campaign_panel.custom_minimum_size = Vector2(560, 240)
	campaign_panel.visible = false
	parent.add_child(campaign_panel)
	var column := VBoxContainer.new()
	campaign_panel.add_child(column)
	campaign_title_label = Label.new()
	campaign_title_label.add_theme_font_size_override("font_size", 26)
	column.add_child(campaign_title_label)
	campaign_subtitle_label = Label.new()
	campaign_subtitle_label.add_theme_font_size_override("font_size", 16)
	campaign_subtitle_label.add_theme_color_override("font_color", Color(0.32, 0.82, 1.0))
	column.add_child(campaign_subtitle_label)
	campaign_dialogue_label = Label.new()
	campaign_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	campaign_dialogue_label.custom_minimum_size = Vector2(500, 104)
	campaign_dialogue_label.add_theme_font_size_override("font_size", 18)
	column.add_child(campaign_dialogue_label)
	campaign_continue_button = Button.new()
	campaign_continue_button.text = "CONTINUE"
	campaign_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	campaign_continue_button.pressed.connect(_advance_campaign_cutscene)
	column.add_child(campaign_continue_button)
	var campaign_node := get_tree().get_first_node_in_group("campaign_director")
	if campaign_node != null and campaign_node.has_signal("cutscene_started"):
		campaign_node.connect("cutscene_started", Callable(self, "_show_campaign_cutscene"))


func _on_campaign_cutscene_started(cutscene: Dictionary) -> void:
	_show_campaign_cutscene(cutscene)
	_save_game_profile(false)


func _show_campaign_cutscene(cutscene: Dictionary) -> void:
	if campaign_panel == null:
		return
	campaign_cutscene_lines.clear()
	var raw_lines: Variant = cutscene.get("lines", [])
	if typeof(raw_lines) == TYPE_ARRAY:
		for raw_line in raw_lines:
			campaign_cutscene_lines.append(str(raw_line))
	campaign_cutscene_index = 0
	campaign_title_label.text = str(cutscene.get("title", "CAMPAIGN UPDATE"))
	campaign_subtitle_label.text = str(cutscene.get("subtitle", "MERIDIAN RESPONSE NETWORK"))
	campaign_dialogue_label.text = campaign_cutscene_lines[0] if not campaign_cutscene_lines.is_empty() else "A new operation is available."
	campaign_panel.visible = true


func _advance_campaign_cutscene() -> void:
	campaign_cutscene_index += 1
	if campaign_cutscene_index >= campaign_cutscene_lines.size():
		campaign_panel.visible = false
		var campaign_node := get_tree().get_first_node_in_group("campaign_director")
		if campaign_node != null:
			campaign_node.call("acknowledge_cutscene")
		_save_game_profile(false)
		return
	campaign_dialogue_label.text = campaign_cutscene_lines[campaign_cutscene_index]


func _track_completed_missions(city: Node) -> void:
	var completed := int(city.get("completed_missions"))
	if completed > last_rewarded_mission_count:
		var earned_points := completed - last_rewarded_mission_count
		last_rewarded_mission_count = completed
		_award_progression_skill_points(earned_points, "MISSION")
	elif completed < last_rewarded_mission_count:
		last_rewarded_mission_count = completed

func _track_completed_side_contracts(side_system: Node) -> void:
	var completed := int(side_system.get("completed_count"))
	if completed > last_rewarded_side_mission_count:
		var earned_points := completed - last_rewarded_side_mission_count
		last_rewarded_side_mission_count = completed
		_award_progression_skill_points(earned_points, "SIDE CONTRACT")
	elif completed < last_rewarded_side_mission_count:
		last_rewarded_side_mission_count = completed

func _award_progression_skill_points(amount: int, source: String, persist: bool = true) -> int:
	if amount <= 0:
		return 0
	var previous_points := clampi(progression_skill_points, 0, 999)
	var awarded_points := mini(amount, 999 - previous_points)
	progression_skill_points = previous_points + awarded_points
	var reward_source := source.strip_edges().to_upper()
	if reward_source.is_empty():
		reward_source = "ACTIVITY"
	if awarded_points <= 0:
		_show_capture_notice("SKILL POINTS MAXED • %s" % reward_source)
		return 0
	var point_label := "POINT" if awarded_points == 1 else "POINTS"
	_show_capture_notice("+%d SKILL %s • %s" % [awarded_points, point_label, reward_source])
	if persist:
		_save_game_profile(false)
	_refresh_progression_panel()
	return awarded_points

func _style_modal_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.032, 0.055, 0.985)
	style.border_color = Color(0.16, 0.58, 0.82, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

func _sync_modal_visibility() -> void:
	if hud_root == null or modal_backdrop == null:
		return
	var active_panel: Control = null
	if skin_panel != null and skin_panel.visible:
		active_panel = skin_panel
	elif progression_panel != null and progression_panel.visible:
		active_panel = progression_panel
	var modal_open := active_panel != null
	if modal_open:
		if modal_saved_visibility.is_empty():
			for child in hud_root.get_children():
				if child != modal_backdrop and child != active_panel:
					modal_saved_visibility[child.get_instance_id()] = child.visible
		for child in hud_root.get_children():
			if child != modal_backdrop and child != active_panel:
				child.visible = false
		active_panel.visible = true
	else:
		for child in hud_root.get_children():
			if child == modal_backdrop:
				continue
			var instance_id := child.get_instance_id()
			if modal_saved_visibility.has(instance_id):
				child.visible = bool(modal_saved_visibility[instance_id])
		modal_saved_visibility.clear()
	modal_backdrop.z_index = 100
	if active_panel != null:
		active_panel.z_index = 101
	modal_backdrop.visible = modal_open

func _add_progression_ui(parent: Control) -> void:
	progression_open_button = _world_button(parent, "HERO UPGRADES", Vector2(-144, 336), _toggle_progression_panel)
	_world_button(parent, "SAVE GAME", Vector2(-144, 386), _save_from_button)
	_world_button(parent, "LOAD GAME", Vector2(-144, 436), _load_from_button)
	progression_panel = PanelContainer.new()
	progression_panel.name = "HeroDevelopmentPanel"
	progression_panel.position = Vector2(18, 68)
	progression_panel.custom_minimum_size = Vector2(390, 520)
	progression_panel.visible = false
	_style_modal_panel(progression_panel)
	parent.add_child(progression_panel)
	var column := VBoxContainer.new()
	progression_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "HERO DEVELOPMENT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "X"
	close.pressed.connect(_set_progression_panel_visible.bind(false))
	header.add_child(close)
	progression_status = Label.new()
	progression_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(progression_status)
	progression_summary = Label.new()
	progression_summary.name = "ProgressionSummary"
	progression_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(progression_summary)
	progression_effects_label = Label.new()
	progression_effects_label.name = "ProgressionLiveOutput"
	progression_effects_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progression_effects_label.custom_minimum_size = Vector2(0, 34)
	progression_effects_label.add_theme_font_size_override("font_size", 12)
	column.add_child(progression_effects_label)
	progression_tabs = HBoxContainer.new()
	progression_tabs.name = "ProgressionCategoryTabs"
	column.add_child(progression_tabs)
	for category in ["FLIGHT", "COMBAT", "RESILIENCE", "SUIT_MODS"]:
		var tab := Button.new()
		tab.name = "ProgressionTab_" + category
		tab.text = "MODS" if category == "SUIT_MODS" else category
		tab.toggle_mode = true
		tab.button_pressed = category == progression_category
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0.0, 44.0)
		tab.focus_mode = Control.FOCUS_ALL
		tab.tooltip_text = "Open the %s upgrade category" % category.replace("_", " ").to_lower()
		tab.pressed.connect(_set_progression_category.bind(category))
		progression_tabs.add_child(tab)
	var tab_count := progression_tabs.get_child_count()
	for tab_index in range(tab_count):
		var focus_tab := progression_tabs.get_child(tab_index) as Button
		var left_tab := progression_tabs.get_child((tab_index - 1 + tab_count) % tab_count) as Button
		var right_tab := progression_tabs.get_child((tab_index + 1) % tab_count) as Button
		if focus_tab != null and left_tab != null and right_tab != null:
			focus_tab.focus_neighbor_left = focus_tab.get_path_to(left_tab)
			focus_tab.focus_neighbor_right = focus_tab.get_path_to(right_tab)
	var scroll := ScrollContainer.new()
	scroll.name = "ProgressionScroll"
	scroll.custom_minimum_size = Vector2(370, 390)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	progression_list = VBoxContainer.new()
	progression_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(progression_list)
	_refresh_progression_panel()
func _toggle_progression_panel() -> void:
	if progression_panel == null:
		return
	if skin_panel != null:
		skin_panel.visible = false
	_set_progression_panel_visible(not progression_panel.visible)

func _set_progression_category(category: String) -> void:
	var normalized := category.to_upper().replace(" ", "_")
	if not ["FLIGHT", "COMBAT", "RESILIENCE", "SUIT_MODS"].has(normalized):
		return
	progression_category = normalized
	if progression_tabs != null:
		for child in progression_tabs.get_children():
			var tab := child as Button
			if tab != null:
				tab.button_pressed = tab.name == "ProgressionTab_" + progression_category
	_refresh_progression_panel()

func _refresh_progression_panel() -> void:
	if progression_panel == null or progression_list == null:
		return
	for child in progression_list.get_children():
		progression_list.remove_child(child)
		child.queue_free()
	_refresh_progression_tab_labels()
	if progression_status != null:
		var mod_name := "NONE" if equipped_suit_mod.is_empty() else str(_find_suit_mod(equipped_suit_mod).get("name", "UNKNOWN"))
		progression_status.text = "SKILL POINTS: %d  |  EQUIPPED MOD: %s" % [progression_skill_points, mod_name]
	if progression_summary != null:
		progression_summary.text = _build_progression_summary()
	if progression_effects_label != null:
		progression_effects_label.text = _build_progression_effect_summary()
	if progression_category == "SUIT_MODS":
		var mod_heading := Label.new()
		mod_heading.name = "SuitModsSection"
		mod_heading.text = "— SUIT MODS —"
		progression_list.add_child(mod_heading)
		for suit_mod in SUIT_MODS:
			var mod_id := str(suit_mod["id"])
			var mod_button := Button.new()
			mod_button.name = "SuitMod_" + mod_id
			mod_button.text = "%s  |  %s" % ["EQUIPPED" if equipped_suit_mod == mod_id else "EQUIP", str(suit_mod["name"])]
			mod_button.tooltip_text = str(suit_mod["description"])
			mod_button.disabled = equipped_suit_mod == mod_id
			mod_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mod_button.custom_minimum_size = Vector2(0.0, 48.0)
			mod_button.focus_mode = Control.FOCUS_ALL
			mod_button.pressed.connect(_equip_suit_mod.bind(mod_id))
			progression_list.add_child(mod_button)
			var mod_effect_label := Label.new()
			mod_effect_label.name = "SuitModEffect_" + mod_id
			mod_effect_label.text = _format_suit_mod_effects(suit_mod.get("stats", {})) + "\n" + _format_suit_mod_comparison(suit_mod)
			mod_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			progression_list.add_child(mod_effect_label)
		_wire_progression_vertical_focus()
		return
	for tree in SKILL_TREES:
		if str(tree["name"]) != progression_category:
			continue
		var heading := Label.new()
		heading.name = "SkillTree_" + str(tree["name"]).to_lower()
		heading.text = "— " + str(tree["name"]) + " TREE —"
		progression_list.add_child(heading)
		var path_row := HBoxContainer.new()
		path_row.name = "SkillTreePath_" + str(tree["name"])
		path_row.alignment = BoxContainer.ALIGNMENT_CENTER
		path_row.add_theme_constant_override("separation", 6)
		var path_skills: Array = tree["skills"]
		for path_index in range(path_skills.size()):
			var path_skill: Dictionary = path_skills[path_index]
			var path_skill_id := str(path_skill["id"])
			var path_unlocked := unlocked_skill_ids.has(path_skill_id)
			var path_available := _is_progression_skill_available(path_skill)
			var path_node := Label.new()
			path_node.name = "PathNode_" + path_skill_id
			path_node.text = ("● " if path_unlocked else ("◉ " if path_available and progression_skill_points > 0 else "○ ")) + str(path_index + 1)
			var path_state := "OWNED" if path_unlocked else ("READY" if path_available and progression_skill_points > 0 else ("NEED SP" if path_available else "LOCKED"))
			path_node.tooltip_text = "%s • %s" % [path_state, str(path_skill["name"])]
			path_node.custom_minimum_size = Vector2(44, 28)
			path_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			path_node.add_theme_font_size_override("font_size", 16)
			var path_color := Color(0.28, 0.92, 0.64) if path_unlocked else (Color(0.25, 0.78, 1.0) if path_available and progression_skill_points > 0 else Color(0.57, 0.61, 0.7))
			path_node.add_theme_color_override("font_color", path_color)
			path_row.add_child(path_node)
			if path_index < path_skills.size() - 1:
				var path_connector := Label.new()
				path_connector.name = "PathConnector_" + str(path_index + 1)
				path_connector.text = "━━›"
				path_connector.add_theme_color_override("font_color", Color(0.42, 0.55, 0.72))
				path_row.add_child(path_connector)
		progression_list.add_child(path_row)
		var path_progress := ProgressBar.new()
		path_progress.name = "SkillTreeProgress_" + str(tree["name"])
		path_progress.min_value = 0.0
		path_progress.max_value = float(path_skills.size())
		path_progress.value = float(_get_progression_skill_counts(str(tree["name"])).x)
		path_progress.show_percentage = false
		path_progress.custom_minimum_size = Vector2(0, 7)
		path_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		path_progress.tooltip_text = "%d / %d skills unlocked" % [int(path_progress.value), path_skills.size()]
		progression_list.add_child(path_progress)
		for skill in tree["skills"]:
			var skill_id := str(skill["id"])
			var unlocked := unlocked_skill_ids.has(skill_id)
			var available := _is_progression_skill_available(skill)
			var prerequisite_id := str(skill.get("prerequisite", ""))
			var prerequisite_name := str(_find_progression_skill(prerequisite_id).get("name", ""))
			var button := Button.new()
			button.name = "Skill_" + skill_id
			var button_state := "OWNED" if unlocked else ("UNLOCK" if available and progression_skill_points > 0 else ("NEED 1 SP" if available else "LOCKED • " + prerequisite_name))
			button.text = "%s  •  %s" % [button_state, str(skill["name"])]
			button.tooltip_text = ("Complete missions to earn points. " + str(skill["effect"])) if available and not unlocked and progression_skill_points < 1 else (str(skill["effect"]) if available or unlocked else "Unlock " + prerequisite_name + " first. " + str(skill["effect"]))
			button.disabled = unlocked or not available or progression_skill_points < 1
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.custom_minimum_size = Vector2(0.0, 48.0)
			button.focus_mode = Control.FOCUS_ALL
			button.pressed.connect(_unlock_progression_skill.bind(skill_id))
			progression_list.add_child(button)
			var effect_label := Label.new()
			effect_label.name = "SkillEffect_" + skill_id
			effect_label.text = ("NODE 1 • START" if prerequisite_id.is_empty() else "NODE • REQUIRES " + prerequisite_name) + "\nEFFECT • " + str(skill["effect"])
			effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			progression_list.add_child(effect_label)
	_wire_progression_vertical_focus()

func _wire_progression_vertical_focus() -> void:
	if progression_tabs == null or progression_list == null:
		return
	var active_tab := progression_tabs.get_node_or_null(NodePath("ProgressionTab_" + progression_category)) as Button
	var action_buttons: Array[Button] = []
	for child in progression_list.get_children():
		var action := child as Button
		if action != null and not action.disabled:
			action_buttons.append(action)
	if active_tab == null or action_buttons.is_empty():
		return
	var first_action := action_buttons[0]
	var last_action := action_buttons[action_buttons.size() - 1]
	active_tab.focus_neighbor_bottom = active_tab.get_path_to(first_action)
	active_tab.focus_neighbor_top = active_tab.get_path_to(last_action)
	first_action.focus_neighbor_top = first_action.get_path_to(active_tab)
	last_action.focus_neighbor_bottom = last_action.get_path_to(active_tab)
	for action_index in range(action_buttons.size()):
		var action_button := action_buttons[action_index]
		if action_index > 0:
			action_button.focus_neighbor_top = action_button.get_path_to(action_buttons[action_index - 1])
		if action_index < action_buttons.size() - 1:
			action_button.focus_neighbor_bottom = action_button.get_path_to(action_buttons[action_index + 1])

func _is_progression_skill_available(skill: Dictionary) -> bool:
	var prerequisite_id := str(skill.get("prerequisite", ""))
	return prerequisite_id.is_empty() or unlocked_skill_ids.has(prerequisite_id)

func _get_progression_skill_counts(category: String) -> Vector2i:
	var unlocked_count := 0
	var total_count := 0
	for tree_value in SKILL_TREES:
		var tree: Dictionary = tree_value
		if str(tree.get("name", "")) != category:
			continue
		var skills: Array = tree.get("skills", [])
		for skill_value in skills:
			var skill: Dictionary = skill_value
			total_count += 1
			if unlocked_skill_ids.has(str(skill.get("id", ""))):
				unlocked_count += 1
	return Vector2i(unlocked_count, total_count)

func _refresh_progression_tab_labels() -> void:
	if progression_tabs == null:
		return
	for category in ["FLIGHT", "COMBAT", "RESILIENCE"]:
		var tab := progression_tabs.get_node_or_null(NodePath("ProgressionTab_" + category)) as Button
		if tab == null:
			continue
		var counts := _get_progression_skill_counts(category)
		var short_name: String = "RES" if category == "RESILIENCE" else category
		tab.text = "%s %d/%d" % [short_name, counts.x, counts.y]
	var mods_tab := progression_tabs.get_node_or_null(NodePath("ProgressionTab_SUIT_MODS")) as Button
	if mods_tab != null:
		mods_tab.text = "MODS ✓" if not equipped_suit_mod.is_empty() else "MODS"

func _build_progression_summary() -> String:
	if progression_category == "SUIT_MODS":
		var equipped := _find_suit_mod(equipped_suit_mod)
		var equipped_name := str(equipped.get("name", "NONE"))
		return "SUIT MODS | %d OPTIONS | EQUIPPED: %s" % [SUIT_MODS.size(), equipped_name]
	var counts := _get_progression_skill_counts(progression_category)
	return "%s TREE | %d/%d UNLOCKED | %d SP AVAILABLE" % [progression_category, counts.x, counts.y, progression_skill_points]

func _build_progression_effect_summary() -> String:
	var hero := get_tree().get_first_node_in_group("player")
	if hero == null:
		return "LIVE OUTPUT | HERO UNAVAILABLE"
	var stat_names: Array[String] = []
	match progression_category:
		"FLIGHT":
			stat_names = ["flight_speed", "flight_acceleration", "flight_vertical_speed"]
		"COMBAT":
			stat_names = ["power_damage", "power_radius", "ground_speed"]
		"RESILIENCE":
			stat_names = ["flight_brake_drag", "flight_vertical_drag", "ground_deceleration"]
		"SUIT_MODS":
			stat_names = ["ground_speed", "acceleration", "flight_speed", "boost_multiplier", "power_damage", "power_radius"]
	var output_rows: Array[String] = []
	for stat_name in stat_names:
		var stat_value: Variant = hero.get(stat_name)
		if stat_value == null:
			continue
		var current_value := float(stat_value)
		var base_value := float(progression_base_stats.get(stat_name, current_value))
		var delta_text := "BASE"
		if not is_zero_approx(base_value):
			var delta_percent := roundi((current_value / base_value - 1.0) * 100.0)
			if delta_percent > 0:
				delta_text = "+%d%%" % delta_percent
			elif delta_percent < 0:
				delta_text = "%d%%" % delta_percent
		output_rows.append("%s %.1f (%s)" % [stat_name.replace("_", " ").to_upper(), current_value, delta_text])
	if output_rows.is_empty():
		return "LIVE OUTPUT | NO TRACKED STATS"
	return "LIVE OUTPUT | " + " | ".join(output_rows)

func _format_suit_mod_effects(stats: Dictionary) -> String:
	var effects := "BONUSES: "
	for stat_value in stats.keys():
		if effects != "BONUSES: ":
			effects += " | "
		var multiplier := float(stats[stat_value])
		var bonus_percent := roundi((multiplier - 1.0) * 100.0)
		effects += "%s +%d%%" % [str(stat_value).replace("_", " ").to_upper(), bonus_percent]
	return effects

func _format_suit_mod_comparison(suit_mod: Dictionary) -> String:
	var candidate_value: Variant = suit_mod.get("stats", {})
	if typeof(candidate_value) != TYPE_DICTIONARY:
		return "VS ACTIVE: COMPARISON UNAVAILABLE"
	var candidate_stats: Dictionary = candidate_value
	var active_mod := _find_suit_mod(equipped_suit_mod)
	var active_stats: Dictionary = active_mod.get("stats", {})
	var stat_names: Array[String] = []
	for stat_value in active_stats.keys():
		stat_names.append(str(stat_value))
	for stat_value in candidate_stats.keys():
		var stat_name := str(stat_value)
		if not stat_names.has(stat_name):
			stat_names.append(stat_name)
	var comparisons: Array[String] = []
	for stat_name in stat_names:
		var active_multiplier := float(active_stats.get(stat_name, 1.0))
		var candidate_multiplier := float(candidate_stats.get(stat_name, 1.0))
		if is_equal_approx(active_multiplier, candidate_multiplier):
			continue
		if is_zero_approx(active_multiplier):
			continue
		var change_percent := roundi((candidate_multiplier / active_multiplier - 1.0) * 100.0)
		var signed_percent := "+" if change_percent > 0 else ""
		comparisons.append("%s %s%d%%" % [stat_name.replace("_", " ").to_upper(), signed_percent, change_percent])
	if comparisons.is_empty():
		return "VS ACTIVE: CURRENT CONFIGURATION"
	return "VS ACTIVE: " + " | ".join(comparisons)

func _all_progression_skills() -> Array[Dictionary]:
	var skills: Array[Dictionary] = []
	for tree in SKILL_TREES:
		for skill in tree["skills"]:
			skills.append(skill)
	return skills

func _find_progression_skill(skill_id: String) -> Dictionary:
	for skill in _all_progression_skills():
		if str(skill["id"]) == skill_id:
			return skill
	return {}

func _find_suit_mod(mod_id: String) -> Dictionary:
	for suit_mod in SUIT_MODS:
		if str(suit_mod["id"]) == mod_id:
			return suit_mod
	return {}

func _unlock_progression_skill(skill_id: String, persist: bool = true) -> void:
	var skill := _find_progression_skill(skill_id)
	if skill.is_empty() or unlocked_skill_ids.has(skill_id) or progression_skill_points < 1 or not _is_progression_skill_available(skill):
		return
	progression_skill_points -= 1
	unlocked_skill_ids.append(skill_id)
	_apply_progression_effects()
	if persist:
		_save_game_profile(false)
	_refresh_progression_panel()
	_show_capture_notice("UPGRADE UNLOCKED: " + str(skill["name"]))
func _equip_suit_mod(mod_id: String, persist: bool = true) -> void:
	if _find_suit_mod(mod_id).is_empty():
		return
	equipped_suit_mod = mod_id
	_apply_progression_effects()
	if persist:
		_save_game_profile(false)
	_refresh_progression_panel()
	_show_capture_notice("SUIT MOD EQUIPPED: " + mod_id.to_upper())
func _cache_progression_base_stats() -> void:
	if progression_stats_cached:
		return
	var hero := get_tree().get_first_node_in_group("player")
	if hero == null:
		return
	var stat_names: Array[String] = [
		"ground_speed", "flight_speed", "flight_acceleration", "flight_vertical_speed",
		"power_damage", "power_radius", "acceleration", "flight_brake_drag",
		"flight_vertical_drag", "ground_deceleration", "boost_multiplier"
	]
	for stat_name in stat_names:
		var value: Variant = hero.get(stat_name)
		if value != null:
			progression_base_stats[stat_name] = float(value)
	progression_stats_cached = true

func _apply_progression_effects() -> void:
	var hero := get_tree().get_first_node_in_group("player")
	if hero == null:
		return
	_cache_progression_base_stats()
	if not progression_stats_cached:
		return
	for stat_name in progression_base_stats:
		hero.set(stat_name, float(progression_base_stats[stat_name]))
	var multipliers: Dictionary = {}
	for skill in _all_progression_skills():
		if unlocked_skill_ids.has(str(skill["id"])):
			var stat_name := str(skill["stat"])
			multipliers[stat_name] = float(multipliers.get(stat_name, 1.0)) * float(skill["multiplier"])
	var suit_mod := _find_suit_mod(equipped_suit_mod)
	if not suit_mod.is_empty():
		var mod_stats: Dictionary = suit_mod["stats"]
		for stat_name in mod_stats:
			multipliers[stat_name] = float(multipliers.get(stat_name, 1.0)) * float(mod_stats[stat_name])
	for stat_name in multipliers:
		if progression_base_stats.has(stat_name):
			hero.set(stat_name, float(progression_base_stats[stat_name]) * float(multipliers[stat_name]))

func _save_from_button() -> void:
	_save_game_profile(true)

func _load_from_button() -> void:
	_load_game_profile(true)

func _save_game_profile(show_notice: bool = false) -> bool:
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null:
		if show_notice:
			_show_capture_notice("SAVE FAILED: HERO NOT FOUND")
		return false
	var player_data := {
		"position": [hero.global_position.x, hero.global_position.y, hero.global_position.z],
		"rotation_y": hero.rotation.y,
		"health": float(hero.get("health")),
		"flying": bool(hero.get("flying")),
		"equipped_skin": str(hero.get_node_or_null("SkinUnlockSystem").get("equipped_id")) if hero.get_node_or_null("SkinUnlockSystem") != null else "founder"
	}
	var city_data: Dictionary = {}
	var city := get_tree().get_first_node_in_group("city_world")
	if city != null:
		var active: Dictionary = city.get("active_mission")
		var mission_data: Dictionary = {}
		if not active.is_empty():
			var destination: Vector3 = active.get("destination", Vector3.ZERO)
			mission_data = {
				"title": str(active.get("title", "INCIDENT")),
				"brief": str(active.get("brief", "")),
				"destination": [destination.x, destination.y, destination.z],
				"reward": int(active.get("reward", 0))
			}
		var discovered: Dictionary = city.get("discovered")
		var waypoint: Vector3 = city.get("waypoint_position")
		city_data = {
			"mission_index": int(city.get("mission_index")),
			"completed_missions": int(city.get("completed_missions")),
			"credits": int(city.get("credits")),
			"active_mission": mission_data,
			"waypoint_name": str(city.get("waypoint_name")),
			"waypoint_position": [waypoint.x, waypoint.y, waypoint.z],
			"discovered": discovered.duplicate(true)
		}
	var side_data: Dictionary = {}
	var side_system := get_tree().get_first_node_in_group("side_mission_spawner")
	if side_system != null:
		side_data = side_system.call("get_save_data")
	var travel_data: Dictionary = {"destination_id": "meridian"}
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system != null and travel_system.has_method("get_active_destination_id"):
		travel_data["destination_id"] = str(travel_system.call("get_active_destination_id"))
	if travel_system != null and travel_system.has_method("get_waypoint_save_data"):
		travel_data["region_waypoint"] = travel_system.call("get_waypoint_save_data")
	var campaign_data: Dictionary = {}
	var campaign_system := get_tree().get_first_node_in_group("campaign_director")
	if campaign_system != null:
		campaign_data = campaign_system.call("get_save_data")
	var payload := {
		"version": 1,
		"player": player_data,
		"side_missions": side_data,
		"travel": travel_data,
		"campaign": campaign_data,
		"progression": {
			"skill_points": progression_skill_points,
			"unlocked_skills": unlocked_skill_ids,
			"equipped_suit_mod": equipped_suit_mod
		},
		"city": city_data
	}
	var save_result: Dictionary = SaveManager.save_profile(GAME_SAVE_PATH, payload)
	if not bool(save_result.get("success", false)):
		var save_error := str(save_result.get("error", "Unknown save error."))
		push_warning("Game save failed: " + save_error)
		if show_notice:
			_show_capture_notice("SAVE FAILED: " + save_error)
		return false
	if show_notice:
		var backup_updated := bool(save_result.get("backup_updated", false))
		_show_capture_notice("GAME SAVED • RECOVERY COPY UPDATED" if backup_updated else "GAME SAVED")
	return true

func _load_game_profile(show_notice: bool = false) -> bool:
	var load_result: Dictionary = SaveManager.load_profile(GAME_SAVE_PATH, 1)
	var payload: Dictionary = load_result.get("data", {})
	if payload.is_empty():
		_apply_progression_effects()
		if show_notice:
			_show_capture_notice("NO VALID GAME SAVE FOUND")
		return false
	var loaded_from_backup := bool(load_result.get("used_backup", false))
	var progression: Dictionary = payload.get("progression", {})
	progression_skill_points = clampi(int(progression.get("skill_points", 3)), 0, 999)
	unlocked_skill_ids.clear()
	var saved_skills: Variant = progression.get("unlocked_skills", [])
	if typeof(saved_skills) == TYPE_ARRAY:
		for value in saved_skills:
			var skill_id := str(value)
			if not _find_progression_skill(skill_id).is_empty() and not unlocked_skill_ids.has(skill_id):
				unlocked_skill_ids.append(skill_id)
	var requested_mod := str(progression.get("equipped_suit_mod", ""))
	equipped_suit_mod = requested_mod if not _find_suit_mod(requested_mod).is_empty() else ""
	var travel_data: Dictionary = payload.get("travel", {})
	var saved_destination_id := str(travel_data.get("destination_id", "meridian"))
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system != null and travel_system.has_method("travel_to"):
		var travel_restored: bool = travel_system.call("travel_to", saved_destination_id)
		if not travel_restored and saved_destination_id != "meridian":
			travel_system.call("travel_to", "meridian")
		if travel_system.has_method("load_waypoint_save_data"):
			var saved_region_waypoint: Variant = travel_data.get("region_waypoint", {})
			if typeof(saved_region_waypoint) == TYPE_DICTIONARY:
				travel_system.call("load_waypoint_save_data", saved_region_waypoint)
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero != null:
		var player_data: Dictionary = payload.get("player", {})
		var position_data: Variant = player_data.get("position", [])
		if typeof(position_data) == TYPE_ARRAY and position_data.size() >= 3:
			hero.global_position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
		hero.rotation.y = float(player_data.get("rotation_y", hero.rotation.y))
		hero.set("health", clampf(float(player_data.get("health", 100.0)), 0.0, 100.0))
		hero.set("flying", bool(player_data.get("flying", false)))
		hero.velocity = Vector3.ZERO
		var skins := hero.get_node_or_null("SkinUnlockSystem")
		var saved_skin := str(player_data.get("equipped_skin", "founder"))
		if skins != null and skins.has_method("equip_skin"):
			skins.call("equip_skin", saved_skin)
	var city := get_tree().get_first_node_in_group("city_world")
	if city != null:
		var city_data: Dictionary = payload.get("city", {})
		city.set("mission_index", maxi(0, int(city_data.get("mission_index", 0))))
		city.set("completed_missions", maxi(0, int(city_data.get("completed_missions", 0))))
		city.set("credits", maxi(0, int(city_data.get("credits", 0))))
		city.set("waypoint_name", str(city_data.get("waypoint_name", "")))
		var waypoint_data: Variant = city_data.get("waypoint_position", [])
		if typeof(waypoint_data) == TYPE_ARRAY and waypoint_data.size() >= 3:
			city.set("waypoint_position", Vector3(float(waypoint_data[0]), float(waypoint_data[1]), float(waypoint_data[2])))
		var saved_discovered: Variant = city_data.get("discovered", {})
		if typeof(saved_discovered) == TYPE_DICTIONARY:
			var discovered: Dictionary = city.get("discovered")
			for landmark_id in discovered.keys():
				if saved_discovered.has(landmark_id):
					discovered[landmark_id] = bool(saved_discovered[landmark_id])
			city.set("discovered", discovered)
		var mission_value: Variant = city_data.get("active_mission", {})
		if typeof(mission_value) == TYPE_DICTIONARY and not mission_value.is_empty():
			var mission: Dictionary = mission_value.duplicate(true)
			var destination_data: Variant = mission.get("destination", [])
			if typeof(destination_data) == TYPE_ARRAY and destination_data.size() >= 3:
				mission["destination"] = Vector3(float(destination_data[0]), float(destination_data[1]), float(destination_data[2]))
				city.set("active_mission", mission)
				city.set("mission_phase", "approach")
			else:
				city.set("active_mission", {})
				city.set("mission_phase", "idle")
		else:
			city.set("active_mission", {})
			city.set("mission_phase", "idle")
		last_rewarded_mission_count = int(city.get("completed_missions"))
	var side_system := get_tree().get_first_node_in_group("side_mission_spawner")
	if side_system != null:
		var side_data: Dictionary = payload.get("side_missions", {})
		side_system.call("load_save_data", side_data)
		last_rewarded_side_mission_count = int(side_system.get("completed_count"))
	var campaign_system := get_tree().get_first_node_in_group("campaign_director")
	if campaign_system != null:
		var campaign_data: Dictionary = payload.get("campaign", {})
		campaign_system.call("load_save_data", campaign_data)
	_apply_progression_effects()
	_refresh_progression_panel()
	if show_notice:
		_show_capture_notice("GAME SAVE RECOVERED FROM BACKUP" if loaded_from_backup else "GAME SAVE LOADED")
	return true

func _add_skin_button(parent: Control) -> void:
	_world_button(parent, "HERO SKINS", Vector2(-144, 284), _toggle_skin_panel)
	skin_panel = PanelContainer.new()
	skin_panel.name = "HeroArmourVaultPanel"
	skin_panel.position = Vector2(18, 68)
	skin_panel.custom_minimum_size = Vector2(370, 590)
	skin_panel.visible = false
	_style_modal_panel(skin_panel)
	parent.add_child(skin_panel)
	var column := VBoxContainer.new()
	skin_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "HERO ARMOUR VAULT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "X"
	close.pressed.connect(_set_skin_panel_visible.bind(false))
	header.add_child(close)
	skin_preview_viewport = SubViewport.new()
	skin_preview_viewport.name = "HeroPreviewViewport"
	skin_preview_viewport.size = Vector2i(350, 220)
	skin_preview_viewport.own_world_3d = true
	var preview_container := SubViewportContainer.new()
	preview_container.custom_minimum_size = Vector2(350, 220)
	preview_container.stretch = false
	preview_container.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_container.gui_input.connect(_on_skin_preview_gui_input)
	preview_container.add_child(skin_preview_viewport)
	column.add_child(preview_container)
	skin_preview_label = Label.new()
	skin_preview_label.text = "DRAG TO ROTATE  •  AUTO ORBIT ENABLED"
	skin_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(skin_preview_label)
	var preview_controls := HBoxContainer.new()
	preview_controls.name = "SkinPreviewControls"
	preview_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(preview_controls)
	var zoom_out := Button.new()
	zoom_out.name = "SkinPreviewZoomOut"
	zoom_out.text = "ZOOM −"
	zoom_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_out.pressed.connect(_adjust_skin_preview_zoom.bind(-0.1))
	preview_controls.add_child(zoom_out)
	skin_preview_zoom_label = Label.new()
	skin_preview_zoom_label.name = "SkinPreviewZoomValue"
	skin_preview_zoom_label.text = "ZOOM 100%"
	skin_preview_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skin_preview_zoom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	skin_preview_zoom_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_controls.add_child(skin_preview_zoom_label)
	var zoom_reset := Button.new()
	zoom_reset.name = "SkinPreviewReset"
	zoom_reset.text = "RESET VIEW"
	zoom_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_reset.pressed.connect(_reset_skin_preview_view)
	preview_controls.add_child(zoom_reset)
	var zoom_in := Button.new()
	zoom_in.name = "SkinPreviewZoomIn"
	zoom_in.text = "ZOOM +"
	zoom_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_in.pressed.connect(_adjust_skin_preview_zoom.bind(0.1))
	preview_controls.add_child(zoom_in)
	var progress := Label.new()
	progress.name = "SkinProgress"
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(progress)
	skin_catalog_filters = HBoxContainer.new()
	skin_catalog_filters.name = "SkinCatalogFilters"
	skin_catalog_filters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var filter_specs: Array[Dictionary] = [
		{"id":"ALL", "label":"ALL"},
		{"id":"UNLOCKED", "label":"OWNED"},
		{"id":"LOCKED", "label":"LOCKED"},
		{"id":"EQUIPPED", "label":"EQUIPPED"}
	]
	for filter_spec in filter_specs:
		var filter_id := str(filter_spec.get("id", "ALL"))
		var filter_button := Button.new()
		filter_button.name = "SkinFilter_" + filter_id
		filter_button.text = str(filter_spec.get("label", filter_id))
		filter_button.toggle_mode = true
		filter_button.custom_minimum_size = Vector2(0.0, 34.0)
		filter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filter_button.pressed.connect(_set_skin_catalog_filter.bind(filter_id))
		skin_catalog_filters.add_child(filter_button)
	column.add_child(skin_catalog_filters)
	skin_catalog_search_input = LineEdit.new()
	skin_catalog_search_input.name = "SkinCatalogSearch"
	skin_catalog_search_input.placeholder_text = "SEARCH SUITS BY NAME OR ID"
	skin_catalog_search_input.clear_button_enabled = true
	skin_catalog_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_catalog_search_input.text_changed.connect(_set_skin_catalog_search)
	column.add_child(skin_catalog_search_input)
	skin_catalog_count_label = Label.new()
	skin_catalog_count_label.name = "SkinCatalogCount"
	skin_catalog_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(skin_catalog_count_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, 180)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	skin_list = VBoxContainer.new()
	skin_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(skin_list)
	_refresh_skin_panel()
	_preview_skin("founder")
	skin_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _toggle_skin_panel() -> void:
	if skin_panel == null:
		return
	_set_skin_panel_visible(not skin_panel.visible)
	if skin_panel.visible:
		_refresh_skin_panel()

func _get_skin_preview_layout(viewport_size: Vector2) -> Dictionary:
	var panel_width := minf(370.0, maxf(180.0, viewport_size.x - 36.0))
	var preview_width := minf(350.0, maxf(160.0, panel_width - 20.0))
	var preview_height := roundi(preview_width * 220.0 / 350.0)
	var panel_height := clampf(viewport_size.y - 88.0, 320.0, 590.0)
	return {
		"panel_size": Vector2(panel_width, panel_height),
		"preview_size": Vector2i(roundi(preview_width), preview_height)
	}

func _get_progression_panel_layout(viewport_size: Vector2) -> Dictionary:
	var panel_width := minf(390.0, maxf(180.0, viewport_size.x - 36.0))
	var panel_height := clampf(viewport_size.y - 88.0, 320.0, 520.0)
	return {
		"panel_size": Vector2(panel_width, panel_height),
		"scroll_size": Vector2(maxf(140.0, panel_width - 20.0), maxf(120.0, panel_height - 180.0))
	}

func _is_progression_viewport_bounds_checkable(viewport_size: Vector2) -> bool:
	var layout := _get_progression_panel_layout(viewport_size)
	var panel_size: Vector2 = layout["panel_size"]
	return viewport_size.x >= panel_size.x + 36.0 and viewport_size.y >= panel_size.y + 88.0

static func get_campaign_panel_layout(viewport_size: Vector2) -> Dictionary:
	var panel_width := minf(560.0, maxf(180.0, viewport_size.x - 32.0))
	var panel_height := clampf(viewport_size.y * 0.34, 168.0, 260.0)
	var panel_position := Vector2((viewport_size.x - panel_width) * 0.5, maxf(120.0, viewport_size.y * 0.16))
	return {
		"position": panel_position,
		"size": Vector2(panel_width, panel_height),
		"dialogue_size": Vector2(maxf(140.0, panel_width - 48.0), maxf(72.0, panel_height - 128.0))
	}


func _refresh_campaign_panel_layout(viewport_size: Vector2 = Vector2.ZERO) -> void:
	if campaign_panel == null or not is_instance_valid(campaign_panel):
		return
	var available_size := viewport_size
	if available_size == Vector2.ZERO:
		var root_viewport := get_viewport()
		if root_viewport == null:
			return
		available_size = root_viewport.get_visible_rect().size
	var layout := get_campaign_panel_layout(available_size)
	campaign_panel.position = layout["position"]
	campaign_panel.custom_minimum_size = layout["size"]
	campaign_panel.size = layout["size"]
	if campaign_dialogue_label != null:
		campaign_dialogue_label.custom_minimum_size = layout["dialogue_size"]


func _refresh_skin_preview_layout() -> void:
	if (skin_panel == null or skin_preview_viewport == null) and progression_panel == null and campaign_panel == null:
		return
	var root_viewport: Viewport = get_viewport()
	if root_viewport == null:
		return
	var available_size := root_viewport.get_visible_rect().size
	if skin_panel != null and skin_preview_viewport != null:
		var layout := _get_skin_preview_layout(available_size)
		var panel_size: Vector2 = layout["panel_size"]
		var preview_size: Vector2i = layout["preview_size"]
		skin_panel.position = Vector2(maxf(12.0, (available_size.x - panel_size.x) * 0.5), maxf(12.0, (available_size.y - panel_size.y) * 0.5))
		skin_panel.custom_minimum_size = panel_size
		skin_panel.size = panel_size
		skin_preview_viewport.size = preview_size
		var preview_container := skin_preview_viewport.get_parent() as SubViewportContainer
		if preview_container != null:
			preview_container.custom_minimum_size = Vector2(preview_size)
			preview_container.size = Vector2(preview_size)
	if campaign_panel != null:
		_refresh_campaign_panel_layout(available_size)
	if progression_panel != null:
		var progression_layout := _get_progression_panel_layout(available_size)
		var progression_panel_size: Vector2 = progression_layout["panel_size"]
		var progression_scroll_size: Vector2 = progression_layout["scroll_size"]
		progression_panel.position = Vector2(maxf(12.0, (available_size.x - progression_panel_size.x) * 0.5), maxf(12.0, (available_size.y - progression_panel_size.y) * 0.5))
		progression_panel.custom_minimum_size = progression_panel_size
		progression_panel.size = progression_panel_size
		var progression_scroll := progression_panel.find_child("ProgressionScroll", true, false) as ScrollContainer
		if progression_scroll != null:
			progression_scroll.custom_minimum_size = progression_scroll_size
			progression_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

func _set_skin_panel_visible(should_be_visible: bool) -> void:
	if skin_panel == null:
		return
	if should_be_visible:
		_refresh_skin_preview_layout()
	if not should_be_visible:
		_clear_skin_preview_touch_state()
		skin_preview_orbit_pause_timer = 0.0
	skin_panel.visible = should_be_visible
	if should_be_visible and progression_panel != null:
		progression_panel.visible = false
	if skin_preview_viewport != null:
		skin_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if should_be_visible else SubViewport.UPDATE_DISABLED
	_sync_modal_visibility()

func _set_progression_panel_visible(should_be_visible: bool) -> void:
	if progression_panel == null:
		return
	if should_be_visible:
		_refresh_skin_preview_layout()
	progression_panel.visible = should_be_visible
	if should_be_visible:
		_set_skin_panel_visible(false)
		_refresh_progression_panel()
		var active_tab := progression_tabs.get_node_or_null(NodePath("ProgressionTab_" + progression_category)) as Button if progression_tabs != null else null
		if active_tab != null and active_tab.is_visible_in_tree():
			active_tab.grab_focus()
	elif progression_open_button != null and is_instance_valid(progression_open_button):
		progression_open_button.grab_focus()
	_sync_modal_visibility()
func _refresh_skin_panel() -> void:
	if skin_panel == null or skin_list == null:
		return
	for child in skin_list.get_children():
		skin_list.remove_child(child)
		child.queue_free()
	var hero := get_tree().get_first_node_in_group("player")
	var skins: Node = hero.get_node_or_null("SkinUnlockSystem") if hero != null else null
	if skins == null:
		return
	var progress_label := skin_panel.find_child("SkinProgress", true, false) as Label
	if progress_label != null:
		progress_label.text = skins.get_progress_text()
	var catalog: Array = skins.get_catalog()
	var catalog_count := 0
	var unlocked_count := 0
	var locked_count := 0
	var equipped_count := 0
	for skin_value in catalog:
		if typeof(skin_value) != TYPE_DICTIONARY:
			continue
		var catalog_skin: Dictionary = skin_value
		catalog_count += 1
		if bool(catalog_skin.get("unlocked", false)):
			unlocked_count += 1
		else:
			locked_count += 1
		if bool(catalog_skin.get("equipped", false)):
			equipped_count += 1
	var filter_counts: Dictionary = {"ALL":catalog_count, "UNLOCKED":unlocked_count, "LOCKED":locked_count, "EQUIPPED":equipped_count}
	var filter_titles: Dictionary = {"ALL":"ALL", "UNLOCKED":"OWNED", "LOCKED":"LOCKED", "EQUIPPED":"EQUIPPED"}
	if skin_catalog_filters != null:
		for filter_key in filter_titles:
			var filter_id := str(filter_key)
			var filter_button := skin_catalog_filters.get_node_or_null(NodePath("SkinFilter_" + filter_id)) as Button
			if filter_button != null:
				filter_button.text = "%s %d" % [str(filter_titles[filter_id]), int(filter_counts.get(filter_id, 0))]
				filter_button.button_pressed = skin_catalog_filter == filter_id
	var visible_count := 0
	for skin_value in catalog:
		if typeof(skin_value) != TYPE_DICTIONARY:
			continue
		var skin: Dictionary = skin_value
		if not _skin_matches_catalog_filter(skin) or not _skin_matches_catalog_search(skin):
			continue
		visible_count += 1
		var skin_id: String = str(skin["id"])
		var row := HBoxContainer.new()
		row.name = "SkinRow_" + skin_id
		skin_list.add_child(row)
		var preview_button := Button.new()
		var rarity: String = str(skin["rarity"])
		var rarity_color := get_skin_rarity_color(rarity)
		var state := "EQUIPPED" if bool(skin["equipped"]) else ("UNLOCKED" if bool(skin["unlocked"]) else "LOCKED")
		preview_button.name = "SkinPreview_" + skin_id
		preview_button.text = "%s • %s • %s" % [rarity.to_upper(), str(skin["name"]), state]
		preview_button.add_theme_color_override("font_color", rarity_color)
		preview_button.add_theme_color_override("font_hover_color", rarity_color.lightened(0.18))
		preview_button.add_theme_color_override("font_pressed_color", rarity_color.darkened(0.12))
		preview_button.custom_minimum_size = Vector2(235, 42)
		preview_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview_button.pressed.connect(_preview_skin.bind(skin_id))
		row.add_child(preview_button)
		var equip_button := Button.new()
		equip_button.name = "SkinEquip_" + skin_id
		equip_button.text = "EQUIP"
		equip_button.custom_minimum_size = Vector2(76, 42)
		equip_button.disabled = not bool(skin["unlocked"]) or bool(skin["equipped"])
		equip_button.pressed.connect(_equip_skin.bind(skin_id))
		row.add_child(equip_button)
		var requirements_label := Label.new()
		requirements_label.name = "SkinRequirements_" + skin_id
		requirements_label.text = _build_skin_unlock_requirement_text(skin, skins)
		requirements_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		requirements_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skin_list.add_child(requirements_label)
		var gate_bar := ProgressBar.new()
		gate_bar.name = "SkinUnlockProgress_" + skin_id
		gate_bar.min_value = 0.0
		gate_bar.max_value = 100.0
		gate_bar.value = _get_skin_unlock_gate_progress(skin, skins)
		gate_bar.show_percentage = false
		var gate_background := StyleBoxFlat.new()
		gate_background.bg_color = Color(0.035, 0.055, 0.09, 0.96)
		gate_background.set_corner_radius_all(5)
		gate_bar.add_theme_stylebox_override("background", gate_background)
		var gate_fill := StyleBoxFlat.new()
		gate_fill.bg_color = rarity_color
		gate_fill.set_corner_radius_all(5)
		gate_bar.add_theme_stylebox_override("fill", gate_fill)
		gate_bar.custom_minimum_size = Vector2(0.0, 9.0)
		gate_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skin_list.add_child(gate_bar)
	if skin_catalog_count_label != null:
		var summary_text := "SHOWING %d / %d • %s" % [visible_count, catalog_count, str(filter_titles.get(skin_catalog_filter, "ALL"))]
		if not skin_catalog_search.is_empty():
			summary_text += " • SEARCH: " + skin_catalog_search
		skin_catalog_count_label.text = summary_text
	if visible_count == 0:
		var empty_label := Label.new()
		empty_label.name = "SkinCatalogEmptyState"
		empty_label.text = _get_skin_catalog_empty_state_text()
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skin_list.add_child(empty_label)

func _get_skin_catalog_empty_state_text() -> String:
	var query := skin_catalog_search.strip_edges()
	if not query.is_empty():
		return "NO SUITS MATCH: " + query.to_upper()
	match skin_catalog_filter:
		"UNLOCKED":
			return "NO OWNED SUITS MATCH THIS FILTER"
		"LOCKED":
			return "NO LOCKED SUITS MATCH THIS FILTER"
		"EQUIPPED":
			return "NO EQUIPPED SUITS MATCH THIS FILTER"
		_:
			return "NO SUITS MATCH THIS FILTER"

func _set_skin_catalog_filter(filter: String) -> void:
	var normalized := filter.strip_edges().to_upper()
	if not ["ALL", "UNLOCKED", "LOCKED", "EQUIPPED"].has(normalized):
		return
	skin_catalog_filter = normalized
	_refresh_skin_panel()

func _skin_matches_catalog_filter(skin: Dictionary) -> bool:
	var unlocked := bool(skin.get("unlocked", false))
	var equipped := bool(skin.get("equipped", false))
	match skin_catalog_filter:
		"UNLOCKED":
			return unlocked
		"LOCKED":
			return not unlocked
		"EQUIPPED":
			return equipped
		_:
			return true

func _set_skin_catalog_search(query: String) -> void:
	skin_catalog_search = query.strip_edges()
	_refresh_skin_panel()

func _skin_matches_catalog_search(skin: Dictionary) -> bool:
	var query := skin_catalog_search.strip_edges().to_lower()
	if query.is_empty():
		return true
	var skin_name := str(skin.get("name", "")).to_lower()
	var skin_id := str(skin.get("id", "")).to_lower()
	return skin_name.contains(query) or skin_id.contains(query)

func _get_skin_unlock_gate_progress(skin: Dictionary, skins: Node) -> float:
	if skins == null:
		return 0.0
	if bool(skin.get("unlocked", false)):
		return 100.0
	var gate_progress: float = 1.0
	var has_gate := false
	var mission_target := maxi(0, int(skin.get("missions", 0)))
	var combat_target := maxi(0, int(skin.get("combat", 0)))
	var flight_target := maxf(0.0, float(skin.get("flight", 0.0)))
	if mission_target > 0:
		has_gate = true
		gate_progress = minf(gate_progress, clampf(float(skins.get("missions_completed")) / float(mission_target), 0.0, 1.0))
	if combat_target > 0:
		has_gate = true
		gate_progress = minf(gate_progress, clampf(float(skins.get("combat_actions")) / float(combat_target), 0.0, 1.0))
	if flight_target > 0.0:
		has_gate = true
		gate_progress = minf(gate_progress, clampf(float(skins.get("flight_distance")) / flight_target, 0.0, 1.0))
	return roundf(gate_progress * 100.0) if has_gate else 100.0


func _build_skin_unlock_requirement_text(skin: Dictionary, skins: Node) -> String:
	if skins == null:
		return "UNLOCK REQUIREMENTS UNAVAILABLE"
	if bool(skin.get("unlocked", false)):
		return "UNLOCKED • ACCESS GRANTED"
	var requirements: Array[String] = []
	var mission_target: int = maxi(0, int(skin.get("missions", 0)))
	var combat_target: int = maxi(0, int(skin.get("combat", 0)))
	var flight_target: float = maxf(0.0, float(skin.get("flight", 0.0)))
	if mission_target > 0:
		var mission_progress: int = clampi(int(skins.get("missions_completed")), 0, mission_target)
		requirements.append("MISSIONS %d/%d (%d LEFT)" % [mission_progress, mission_target, mission_target - mission_progress])
	if combat_target > 0:
		var combat_progress: int = clampi(int(skins.get("combat_actions")), 0, combat_target)
		requirements.append("COMBAT %d/%d (%d LEFT)" % [combat_progress, combat_target, combat_target - combat_progress])
	if flight_target > 0.0:
		var flight_progress: int = floori(clampf(float(skins.get("flight_distance")), 0.0, flight_target))
		requirements.append("FLIGHT %d/%dM (%dM LEFT)" % [flight_progress, ceili(flight_target), maxi(0, ceili(flight_target) - flight_progress)])
	if requirements.is_empty():
		return "UNLOCKED • NO REQUIREMENTS"
	var gate_percent := roundi(_get_skin_unlock_gate_progress(skin, skins))
	return "LOCKED • GATE %d%% • %s" % [gate_percent, " | ".join(requirements)]

func _on_skin_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var screen_touch := event as InputEventScreenTouch
		if screen_touch.pressed:
			skin_preview_touch_points[screen_touch.index] = screen_touch.position
			skin_preview_pinch_distance = _get_skin_preview_pinch_distance() if skin_preview_touch_points.size() >= 2 else 0.0
		else:
			skin_preview_touch_points.erase(screen_touch.index)
			skin_preview_pinch_distance = _get_skin_preview_pinch_distance() if skin_preview_touch_points.size() >= 2 else 0.0
		return
	if event is InputEventScreenDrag:
		var screen_drag := event as InputEventScreenDrag
		if skin_preview_touch_points.has(screen_drag.index):
			skin_preview_touch_points[screen_drag.index] = screen_drag.position
			if skin_preview_touch_points.size() >= 2:
				var next_distance := _get_skin_preview_pinch_distance()
				if skin_preview_pinch_distance > 0.0 and next_distance > 0.0:
					_apply_skin_preview_pinch(next_distance - skin_preview_pinch_distance)
				skin_preview_pinch_distance = next_distance
				return
			_apply_skin_preview_drag(screen_drag.relative)
			return
		_apply_skin_preview_drag(screen_drag.relative)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var mouse_motion := event as InputEventMouseMotion
		_apply_skin_preview_drag(mouse_motion.relative)

func _get_skin_preview_pinch_distance() -> float:
	if skin_preview_touch_points.size() < 2:
		return 0.0
	var first_position := Vector2.ZERO
	var has_first_position := false
	for touch_index in skin_preview_touch_points:
		var touch_value: Variant = skin_preview_touch_points[touch_index]
		var touch_position: Vector2 = touch_value
		if not has_first_position:
			first_position = touch_position
			has_first_position = true
		else:
			return first_position.distance_to(touch_position)
	return 0.0

func _apply_skin_preview_pinch(distance_delta: float) -> void:
	if skin_preview_model == null or not is_instance_valid(skin_preview_model) or is_zero_approx(distance_delta):
		return
	_note_skin_preview_interaction()
	_set_skin_preview_zoom(skin_preview_zoom + distance_delta * 0.0015)

func _apply_skin_preview_drag(relative: Vector2) -> void:
	if skin_preview_model == null or not is_instance_valid(skin_preview_model):
		return
	_note_skin_preview_interaction()
	skin_preview_model.rotate_y(-relative.x * 0.012)
	if not is_zero_approx(relative.y):
		_set_skin_preview_zoom(skin_preview_zoom - relative.y * 0.002)

func _adjust_skin_preview_zoom(amount: float) -> void:
	_note_skin_preview_interaction()
	_set_skin_preview_zoom(skin_preview_zoom + amount)

func _set_skin_preview_zoom(zoom: float) -> void:
	skin_preview_zoom = clampf(zoom, 0.75, 1.25)
	if skin_preview_model != null and is_instance_valid(skin_preview_model):
		skin_preview_model.scale = Vector3.ONE * skin_preview_zoom
	if skin_preview_zoom_label != null:
		skin_preview_zoom_label.text = "ZOOM %d%%" % roundi(skin_preview_zoom * 100.0)

func _reset_skin_preview_view() -> void:
	_clear_skin_preview_touch_state()
	skin_preview_orbit_pause_timer = 0.0
	_set_skin_preview_zoom(1.0)
	if skin_preview_model != null and is_instance_valid(skin_preview_model):
		skin_preview_model.rotation = Vector3.ZERO

func _preview_skin(skin_id: String) -> void:
	var hero := get_tree().get_first_node_in_group("player")
	if hero == null or skin_preview_viewport == null:
		return
	_clear_skin_preview_touch_state()
	skin_preview_orbit_pause_timer = 0.0
	skin_preview_model = hero.create_skin_preview(skin_preview_viewport, skin_id)
	skin_preview_zoom = 1.0
	if skin_preview_model != null:
		skin_preview_model.scale = Vector3.ONE
		skin_preview_model.rotation = Vector3.ZERO
	if skin_preview_zoom_label != null:
		skin_preview_zoom_label.text = "ZOOM 100%"
	var skins := hero.get_node_or_null("SkinUnlockSystem")
	var skin_data: Dictionary = skins.call("_find_skin", skin_id) if skins != null else {}
	var unlocked_ids: Variant = skins.get("unlocked") if skins != null else []
	var is_unlocked: bool = unlocked_ids is Array and unlocked_ids.has(skin_id)
	var is_equipped: bool = skins != null and str(skins.get("equipped_id")) == skin_id
	var preview_state: String = "EQUIPPED" if is_equipped else ("UNLOCKED" if is_unlocked else "LOCKED")
	if skin_preview_label != null:
		skin_preview_label.text = "%s | %s | %s | DRAG TO ROTATE • VERTICAL DRAG / PINCH TO ZOOM" % [str(skin_data.get("rarity", "SUIT")).to_upper(), str(skin_data.get("name", skin_id)), preview_state]
		skin_preview_label.add_theme_color_override("font_color", get_skin_rarity_color(str(skin_data.get("rarity", "SUIT"))))

func open_skin_vault_for_qa(skin_id: String = "void_emperor") -> void:
	if skin_panel != null:
		skin_panel.visible = true
		_refresh_skin_panel()
		_preview_skin(skin_id)

func preview_skin_for_qa(skin_id: String) -> bool:
	_preview_skin(skin_id)
	return skin_preview_model != null

func _equip_skin(skin_id: String) -> void:
	var hero := get_tree().get_first_node_in_group("player")
	if hero == null:
		return
	var skins := hero.get_node_or_null("SkinUnlockSystem")
	if skins != null and skins.equip_skin(skin_id):
		_refresh_skin_panel()
		_show_capture_notice("EQUIPPED: " + skin_id.to_upper())

func _add_capture_button(parent: Control) -> void:
	var button := Button.new()
	button.text = "SCREENSHOT"
	button.size = Vector2(126, 48)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.position = Vector2(-144, 16)
	button.modulate = Color(0.82, 0.9, 1.0, 0.92)
	button.pressed.connect(_capture_screenshot)
	parent.add_child(button)

func _add_qa_button(parent: Control) -> void:
	var button := Button.new()
	button.text = "QA / SELF-TEST"
	button.size = Vector2(146, 42)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.position = Vector2(-164, 72)
	button.modulate = Color(0.75, 0.9, 1.0, 0.88)
	button.pressed.connect(_run_self_test)
	parent.add_child(button)

func _run_self_test() -> void:
	if get_tree().get_nodes_in_group("qa_runner").is_empty():
		var runner = SelfTest.new()
		runner.add_to_group("qa_runner")
		add_child(runner)

func _capture_screenshot() -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_show_capture_notice("Screenshot failed: viewport image unavailable")
		return
	var directory := "user://captures"
	var absolute_directory := ProjectSettings.globalize_path(directory)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_directory)
	if directory_error != OK:
		_show_capture_notice("Screenshot folder error: " + error_string(directory_error))
		return
	var filename := "gameplay-%d.png" % Time.get_ticks_msec()
	var path := directory + "/" + filename
	var save_error := image.save_png(path)
	if save_error == OK:
		_show_capture_notice("Saved: " + path)
	else:
		_show_capture_notice("Screenshot save failed: " + error_string(save_error))

func _show_capture_notice(message: String) -> void:
	capture_notice = message
	capture_notice_time = 4.0

static func get_touch_button_position(offset: Vector2, button_size: Vector2, left_side: bool) -> Vector2:
	# Right-anchored offsets describe the button's right edge, not its left edge.
	return offset if left_side else Vector2(offset.x - button_size.x, offset.y)


func _button(parent: Control, caption: String, action: String, offset: Vector2, left_side: bool, button_size: Vector2) -> void:
	var button := Button.new()
	button.text = caption
	button.size = button_size
	button.anchor_left = 0.0 if left_side else 1.0
	button.anchor_right = button.anchor_left
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = get_touch_button_position(offset, button_size, left_side)
	button.modulate = Color(0.88, 0.93, 1.0, 0.82)
	button.custom_minimum_size = Vector2(maxf(button_size.x, 68.0), maxf(button_size.y, 60.0))
	button.add_theme_font_size_override("font_size", 16 if caption.length() > 5 else 20)
	button.tooltip_text = "Hold to activate: " + action.replace("_", " ").to_upper()
	_configure_touch_feedback(button)
	button.button_down.connect(func(): Input.action_press(action))
	button.button_up.connect(func(): Input.action_release(action))
	parent.add_child(button)


func _configure_touch_feedback(button: Button) -> void:
	button.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.07, 0.12, 0.19, 0.88)
	normal.border_color = Color(0.34, 0.72, 0.94, 0.78)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 5.0
	normal.content_margin_bottom = 5.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.12, 0.24, 0.34, 0.96)
	hover.border_color = Color(0.56, 0.88, 1.0, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.20, 0.42, 0.56, 1.0)
	pressed.border_color = Color(0.78, 0.96, 1.0, 1.0)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color(1.0, 0.82, 0.34, 1.0)
	focus.set_border_width_all(3)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)


func _add_regional_map_ui(parent: Control) -> void:
	regional_map_panel = PanelContainer.new()
	regional_map_panel.name = "RegionalMapPanel"
	regional_map_panel.position = Vector2(290, 110)
	regional_map_panel.custom_minimum_size = Vector2(560, 430)
	regional_map_panel.visible = false
	parent.add_child(regional_map_panel)

	var column := VBoxContainer.new()
	regional_map_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "REGIONAL FIELD MAP"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "X"
	close_button.pressed.connect(func(): regional_map_panel.visible = false)
	header.add_child(close_button)

	regional_map_status = Label.new()
	regional_map_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(regional_map_status)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(530, 290)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	regional_map_list = VBoxContainer.new()
	regional_map_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(regional_map_list)

	var clear_button := Button.new()
	clear_button.text = "CLEAR REGIONAL WAYPOINT"
	clear_button.pressed.connect(_clear_region_waypoint)
	column.add_child(clear_button)
	_refresh_regional_map_ui()

func _refresh_regional_map_ui() -> void:
	if regional_map_list == null or regional_map_status == null:
		return
	for child in regional_map_list.get_children():
		child.queue_free()
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system == null or not travel_system.has_method("get_active_destination_data"):
		regional_map_status.text = "REGIONAL TRAVEL SYSTEM UNAVAILABLE"
		return
	if travel_system.has_method("is_home_region") and bool(travel_system.call("is_home_region")):
		regional_map_status.text = "DEPLOY TO AN INTERNATIONAL REGION TO ACCESS ITS FIELD MAP."
		return

	var destination: Dictionary = travel_system.call("get_active_destination_data")
	regional_map_status.text = "%s  |  %s\n%s" % [
		str(destination.get("name", "REGION")),
		str(destination.get("country", "")),
		str(destination.get("operation", destination.get("summary", "Regional deployment area.")))
	]
	var points: Array = travel_system.call("get_region_map_points")
	for point_value in points:
		if typeof(point_value) != TYPE_DICTIONARY:
			continue
		var point: Dictionary = point_value
		var point_name := str(point.get("name", "Waypoint"))
		var point_position: Vector3 = point.get("position", Vector3.ZERO)
		var point_button := Button.new()
		var discovery_state := "FOUND" if bool(point.get("discovered", false)) else "UNSCANNED"
		point_button.text = "%s  •  SET WAYPOINT  •  %s" % [discovery_state, point_name.to_upper()]
		point_button.tooltip_text = str(point.get("description", "Regional navigation point."))
		point_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		point_button.pressed.connect(_set_region_waypoint.bind(point_name, point_position))
		regional_map_list.add_child(point_button)

func _set_region_waypoint(label: String, position: Vector3) -> void:
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system != null and travel_system.has_method("set_waypoint"):
		travel_system.call("set_waypoint", label, position)
		if regional_map_status != null:
			regional_map_status.text = "WAYPOINT SET: " + label.to_upper()
		if regional_map_panel != null and regional_map_panel.visible:
			_refresh_regional_map_ui()
		_show_capture_notice("REGIONAL WAYPOINT SET: " + label.to_upper())

func _clear_region_waypoint() -> void:
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system != null and travel_system.has_method("clear_waypoint"):
		travel_system.call("clear_waypoint")
		if regional_map_status != null:
			regional_map_status.text = "REGIONAL WAYPOINT CLEARED"
		if regional_map_panel != null and regional_map_panel.visible:
			_refresh_regional_map_ui()
		_show_capture_notice("REGIONAL WAYPOINT CLEARED")

func _add_global_travel_ui(parent: Control) -> void:
	global_travel_panel = PanelContainer.new()
	global_travel_panel.name = "GlobalTravelPanel"
	global_travel_panel.position = Vector2(18, 120)
	global_travel_panel.custom_minimum_size = Vector2(370, 0)
	global_travel_panel.visible = false
	parent.add_child(global_travel_panel)
	var column := VBoxContainer.new()
	global_travel_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "GLOBAL DESTINATIONS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "X"
	close_button.pressed.connect(func(): global_travel_panel.visible = false)
	header.add_child(close_button)
	var description := Label.new()
	description.text = "Select a region to deploy. HOME returns to Meridian District."
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(350, 300)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	global_travel_list = VBoxContainer.new()
	global_travel_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(global_travel_list)
	_refresh_global_travel_panel()

func _toggle_global_travel_panel() -> void:
	if global_travel_panel == null:
		return
	if progression_panel != null:
		progression_panel.visible = false
	if skin_panel != null:
		skin_panel.visible = false
	if regional_map_panel != null:
		regional_map_panel.visible = false
	global_travel_panel.visible = not global_travel_panel.visible
	if global_travel_panel.visible:
		_refresh_global_travel_panel()

func _refresh_global_travel_panel() -> void:
	if global_travel_list == null:
		return
	for child in global_travel_list.get_children():
		child.queue_free()
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system == null:
		var missing := Label.new()
		missing.text = "TRAVEL SYSTEM UNAVAILABLE"
		global_travel_list.add_child(missing)
		return
	var destinations: Array = travel_system.call("get_destinations")
	for destination_value in destinations:
		if typeof(destination_value) != TYPE_DICTIONARY:
			continue
		var destination: Dictionary = destination_value
		var destination_id := str(destination.get("id", ""))
		if destination_id.is_empty():
			continue
		var button := Button.new()
		button.text = "%s  |  %s" % [str(destination.get("name", "Unknown")), str(destination.get("country", ""))]
		button.tooltip_text = str(destination.get("summary", ""))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_travel_to_destination.bind(destination_id))
		global_travel_list.add_child(button)

func _travel_to_destination(destination_id: String) -> void:
	var travel_system := get_tree().get_first_node_in_group("global_travel_system")
	if travel_system == null:
		_show_capture_notice("TRAVEL SYSTEM UNAVAILABLE")
		return
	var travelled: bool = travel_system.call("travel_to", destination_id)
	if not travelled:
		_show_capture_notice("TRAVEL FAILED: CHECK DEPLOYMENT STATE")
		return
	global_travel_panel.visible = false
	if regional_map_panel != null:
		regional_map_panel.visible = false
	var destination_label: String = travel_system.call("get_active_destination_label")
	_show_capture_notice("ARRIVED: " + destination_label.to_upper())
