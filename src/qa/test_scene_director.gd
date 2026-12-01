extends Node3D
## Deterministic gameplay showcase director. Attached only to isolated QA scenes.
@export_enum("walking", "running", "jumping", "flying", "combat_combos", "environment", "skins") var scenario := "walking"

var elapsed := 0.0
var hero: CharacterBody3D
var target: Node3D
var city: Node
var start_position := Vector3.ZERO
var finished := false
var combat_hits := 0
var skin_stage_index := 0

func _ready() -> void:
	call_deferred("_begin")

func _begin() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	target = get_tree().get_first_node_in_group("training_targets") as Node3D
	city = get_tree().get_first_node_in_group("city_world")
	if hero == null:
		push_error("TEST_SCENE_%s: player missing" % scenario.to_upper())
		return
	start_position = hero.global_position
	print("TEST_SCENE_STARTED=%s" % scenario)
	if scenario == "combat_combos" and target != null:
		target.global_position = hero.global_position - hero.global_basis.z * 2.0
	if scenario == "environment" and city != null and city.has_method("pulse_scan"):
		hero.global_position = Vector3(0, 0, -68)
		city.call("pulse_scan")
		city.call("accept_next_mission")
	if scenario == "skins":
		var skin_system := hero.get_node_or_null("SkinUnlockSystem")
		var hud := get_tree().get_first_node_in_group("game_hud")
		if hud != null:
			hud.call("open_skin_vault_for_qa", "solar_surge")
		if skin_system != null:
			print("SKIN_SHOWCASE_UNLOCKED_COUNT=%d" % skin_system.unlocked.size())

func _process(delta: float) -> void:
	if hero == null or finished:
		return
	elapsed += delta
	match scenario:
		"walking":
			_set_action("move_forward", elapsed > 0.6 and elapsed < 4.0)
			_set_action("move_left", elapsed > 4.0 and elapsed < 5.5)
		"running":
			_set_action("move_forward", elapsed > 0.5 and elapsed < 7.5)
		"jumping":
			_set_action("move_forward", elapsed > 0.5 and elapsed < 5.5)
			_set_action("jump", elapsed > 1.2 and elapsed < 1.32 or elapsed > 3.2 and elapsed < 3.32)
		"flying":
			_set_action("flight_toggle", elapsed > 0.4 and elapsed < 0.48)
			_set_action("move_forward", elapsed > 1.0 and elapsed < 7.5)
			_set_action("boost", elapsed > 2.2 and elapsed < 4.5)
			_set_action("ascend", elapsed > 1.2 and elapsed < 2.0)
			_set_action("flight_brake", elapsed > 5.2 and elapsed < 6.1)
			_set_action("descend", elapsed > 6.2 and elapsed < 7.0)
		"combat_combos":
			_run_combat_choreography()
		"environment":
			_set_action("move_forward", elapsed > 0.5 and elapsed < 4.0)
			_set_action("move_right", elapsed > 4.0 and elapsed < 6.0)
			_set_action("move_forward", elapsed > 6.0 and elapsed < 8.0)
		"skins":
			var skin_system := hero.get_node_or_null("SkinUnlockSystem")
			var hud := get_tree().get_first_node_in_group("game_hud")
			if skin_system != null:
				if elapsed >= 0.8 and skin_stage_index < 1:
					var equipped_solar: bool = skin_system.equip_skin("solar_surge")
					print("SKIN_STAGE_SOLAR_EQUIPPED=%s" % equipped_solar)
					if hud != null: hud.call("preview_skin_for_qa", "solar_surge")
					skin_stage_index = 1
				if elapsed >= 2.3 and skin_stage_index < 2:
					var equipped_storm: bool = skin_system.equip_skin("storm_breaker")
					print("SKIN_STAGE_STORM_EQUIPPED=%s" % equipped_storm)
					if hud != null: hud.call("preview_skin_for_qa", "storm_breaker")
					skin_stage_index = 2
				if elapsed >= 4.0 and skin_stage_index < 3:
					var equipped_void: bool = skin_system.equip_skin("void_emperor")
					print("SKIN_STAGE_VOID_EQUIPPED=%s" % equipped_void)
					if hud != null: hud.call("preview_skin_for_qa", "void_emperor")
					skin_stage_index = 3
				if elapsed >= 6.0 and skin_stage_index < 4:
					var equipped_genesis: bool = skin_system.equip_skin("genesis_ascendant")
					print("SKIN_STAGE_GENESIS_EQUIPPED=%s LIVE_EFFECTS=%s" % [equipped_genesis, hero.skin_effect_root != null])
					if hud != null: hud.call("preview_skin_for_qa", "genesis_ascendant")
					skin_stage_index = 4
	if scenario == "environment" and city != null and elapsed > 4.0 and city.get("mission_phase") == "clear":
		for hostile in city.get("mission_hostiles"):
			if is_instance_valid(hostile):
				var hostile_health := float(hostile.get("health"))
				var has_damage_reduction := bool(hostile.get("super_armor")) and str(hostile.get("archetype")) != "boss"
				var damage_scale: float = 0.72 if has_damage_reduction else 1.0
				var lethal_damage := hostile_health / damage_scale + 1.0
				hostile.call("take_damage", lethal_damage, Vector3.ZERO)
		hero.global_position = Vector3(0, 0, -82)
	if elapsed >= 9.0:
		_finish()

func _run_combat_choreography() -> void:
	if hero.combat == null:
		return
	var combat: Node = hero.combat
	var attack_times := [0.8, 1.18, 1.56, 1.94, 2.65, 3.5, 4.35, 5.2, 6.0]
	for attack_time in attack_times:
		if elapsed >= attack_time and elapsed < attack_time + 0.12:
			if attack_time < 2.2:
				combat.light_cooldown = 0.0
				combat.light_attack()
				combat_hits += 1
			elif attack_time < 3.0:
				combat.heavy_cooldown = 0.0
				combat.heavy_attack()
			elif attack_time < 4.0:
				combat.ability_cooldown = 0.0
				combat.sweep_attack()
			elif attack_time < 4.8:
				combat.dodge()
			elif attack_time < 5.6:
				combat.start_parry()
			else:
				combat.cycle_ability()
				combat.ability_cooldown = 0.0
				combat.activate_ability()

func _set_action(action: String, active: bool) -> void:
	if active and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not active and Input.is_action_pressed(action):
		Input.action_release(action)

func _finish() -> void:
	finished = true
	for action in ["move_forward", "move_left", "move_right", "jump", "flight_toggle", "boost", "ascend", "descend", "flight_brake", "punch", "heavy_attack", "dodge", "parry", "ability_cycle", "power"]:
		Input.action_release(action)
	var displacement := hero.global_position.distance_to(start_position)
	var passed := true
	match scenario:
		"walking", "running", "jumping":
			passed = displacement > 0.25
		"environment":
			var completed_count := int(city.get("completed_missions")) if city != null else 0
			var remaining_count := int(city.call("_remaining_mission_hostiles")) if city != null else -1
			var final_phase := str(city.get("mission_phase")) if city != null else "missing"
			print("ENVIRONMENT_MISSION_STATE completed=%d remaining=%d phase=%s" % [completed_count, remaining_count, final_phase])
			passed = displacement > 0.25 and completed_count > 0 and remaining_count == 0 and final_phase == "idle"
		"flying":
			passed = hero.get_flight_telemetry().get("flying", false) == false or displacement > 0.25
		"combat_combos":
			passed = combat_hits >= 4
		"skins":
			var skin_system := hero.get_node_or_null("SkinUnlockSystem")
			var hud := get_tree().get_first_node_in_group("game_hud")
			var preview_effects: Node = hud.skin_preview_model.find_child("SkinSignatureEffects", true, false) if hud != null and hud.skin_preview_model != null else null
			print("SKIN_SHOWCASE_FINAL equipped=%s unlocked=%d live_effects=%s menu_open=%s preview=%s preview_effects=%s" % [skin_system.equipped_id if skin_system != null else "none", skin_system.unlocked.size() if skin_system != null else 0, hero.skin_effect_root != null, hud != null and hud.skin_panel.visible, hud != null and hud.skin_preview_model != null, preview_effects != null])
			passed = skin_system != null and skin_system.unlocked.size() >= 6 and skin_system.equipped_id == "genesis_ascendant" and hero.skin_effect_root != null and hud != null and hud.skin_panel.visible and hud.skin_preview_model != null and preview_effects != null
	print("TEST_SCENE_DISPLACEMENT_%s=%.3f" % [scenario.to_upper(), displacement])
	print("TEST_SCENE_RESULT=%s:%s" % [scenario, "PASS" if passed else "FAIL"])
	if not passed:
		push_error("Test scene %s did not meet its movement/combat assertion." % scenario)
