extends Node
## Modular combat state. HeroController remains authoritative for CharacterBody3D physics.
const LIGHT_RANGE := 4.8
const SWEEP_RADIUS := 5.6
const HEAVY_RANGE := 5.8
const SLAM_RADIUS := 7.0
const ABILITY_RADIUS := 8.0
const FINISHER_RADIUS := 5.5
const AIR_COMBO_WINDOW := 2.4
const AIR_DASH_COOLDOWN := 0.72
const LIGHT_INPUT_BUFFER_SECONDS := 0.18
const TARGET_FRONT_DOT_MIN := -0.18
const TARGET_LOCK_HOLD_SECONDS := 0.34
const TARGET_LOCK_SCORE_MULTIPLIER := 0.90
const MAX_TARGETS_SCANNED := 64
const MAX_DAMAGE_PER_HIT := 120.0
const MAX_KNOCKBACK_PER_HIT := 42.0
const ABILITY_NAMES := ["SHOCKWAVE", "GUARD BREAK", "KINETIC SURGE"]
var hero: CharacterBody3D
var combo_stage := 0
var combo_window := 0.0
var light_cooldown := 0.0
var heavy_cooldown := 0.0
var dodge_cooldown := 0.0
var dodge_timer := 0.0
var parry_timer := 0.0
var ability_cooldown := 0.0
var finisher_cooldown := 0.0
var slam_pending := false
var rage := 0.0
var selected_ability := 0
var surge_timer := 0.0
var air_combo_window := 0.0
var air_combo_count := 0
var air_dash_cooldown := 0.0
var heavy_charge_active := false
var heavy_charge_time := 0.0
var _light_buffer_remaining := 0.0
var _last_target_instance_id := 0
var _target_lock_remaining := 0.0
var _last_target_scan_count := 0
var _last_target_line_of_sight_queries := 0
const HEAVY_CHARGE_MAX_TIME := 1.25

func configure(owner: CharacterBody3D) -> void:
	hero = owner

static func defense_action_available(dodge_remaining: float, parry_remaining: float) -> bool:
	return dodge_remaining <= 0.0 and parry_remaining <= 0.0

static func next_light_combo_stage(current_stage: int, remaining_window: float) -> int:
	if remaining_window <= 0.0:
		return 1
	return (clampi(current_stage, 0, 3) % 4) + 1

func _process(delta: float) -> void:
	light_cooldown = maxf(0.0, light_cooldown - delta)
	_light_buffer_remaining = maxf(0.0, _light_buffer_remaining - delta)
	_target_lock_remaining = maxf(0.0, _target_lock_remaining - delta)
	if _target_lock_remaining <= 0.0:
		_last_target_instance_id = 0
	heavy_cooldown = maxf(0.0, heavy_cooldown - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	dodge_timer = maxf(0.0, dodge_timer - delta)
	parry_timer = maxf(0.0, parry_timer - delta)
	ability_cooldown = maxf(0.0, ability_cooldown - delta)
	finisher_cooldown = maxf(0.0, finisher_cooldown - delta)
	combo_window = maxf(0.0, combo_window - delta)
	surge_timer = maxf(0.0, surge_timer - delta)
	air_combo_window = maxf(0.0, air_combo_window - delta)
	air_dash_cooldown = maxf(0.0, air_dash_cooldown - delta)
	if air_combo_window <= 0.0:
		air_combo_count = 0
	if heavy_charge_active:
		heavy_charge_time = minf(HEAVY_CHARGE_MAX_TIME, heavy_charge_time + delta)
	if combo_window <= 0.0:
		combo_stage = 0
	if _light_buffer_remaining > 0.0 and light_cooldown <= 0.0 and not heavy_charge_active and not slam_pending:
		_light_buffer_remaining = 0.0
		light_attack()

func light_attack() -> bool:
	if hero == null:
		return false
	if not hero.is_on_floor() and air_combo_window > 0.0:
		return air_juggle_attack()
	if light_cooldown > 0.0:
		# Tuned: accept one short buffered tap so rapid combo inputs are not lost between animation beats.
		_light_buffer_remaining = LIGHT_INPUT_BUFFER_SECONDS
		return true
	combo_stage = next_light_combo_stage(combo_stage, combo_window)
	combo_window = 0.82
	var pose_kind := "medium" if combo_stage == 2 else "light"
	if hero.has_method("play_combat_animation"):
		hero.call("play_combat_animation", pose_kind, 0.55 + float(combo_stage) * 0.12)
	_record_skin_progress()
	light_cooldown = 0.22
	var target := _nearest_target(LIGHT_RANGE)
	if target != null:
		var damage := 12.0 + float(combo_stage) * 4.0
		var impulse := _knockback(target, 5.0 + float(combo_stage) * 1.8)
		if combo_stage == 4:
			impulse.y = 4.5
		_damage_target(target, damage, impulse)
		_add_rage(9.0 + float(combo_stage) * 2.0)
	_feedback(0.12, 0.26, 0.055)
	return true


func sweep_attack() -> bool:
	if hero == null or ability_cooldown > 0.0:
		return false
	ability_cooldown = 0.72
	_light_buffer_remaining = 0.0
	combo_window = 0.0
	combo_stage = 0
	if hero.has_method("play_combat_animation"):
		hero.call("play_combat_animation", "sweep", 0.85)
	_record_skin_progress()
	var hit_count := 0
	for node in get_tree().get_nodes_in_group("training_targets"):
		if node is Node3D:
			var offset: Vector3 = node.global_position - hero.global_position
			if offset.length() <= SWEEP_RADIUS:
				_damage_target(node, 24.0, offset.normalized() * 10.0 + Vector3.UP * 4.0)
				hit_count += 1
	if hit_count > 0:
		_add_rage(8.0 * float(hit_count))
	_feedback(0.24, 0.72, 0.12)
	return true

func begin_heavy_charge() -> bool:
	if hero == null or heavy_cooldown > 0.0 or heavy_charge_active:
		return false
	heavy_charge_active = true
	heavy_charge_time = 0.0
	return true

func release_heavy_charge() -> bool:
	if not heavy_charge_active:
		return false
	var charge_ratio := clampf(heavy_charge_time / HEAVY_CHARGE_MAX_TIME, 0.0, 1.0)
	heavy_charge_active = false
	heavy_charge_time = 0.0
	return heavy_attack(charge_ratio)

func heavy_attack(charge_ratio: float = 0.0) -> bool:
	if hero == null:
		return false
	if not hero.is_on_floor() and air_combo_window > 0.0:
		return start_air_slam()
	if heavy_cooldown > 0.0:
		return false
	var charge := clampf(charge_ratio, 0.0, 1.0)
	_light_buffer_remaining = 0.0
	if combo_stage >= 2 and combo_window > 0.0:
		return geyser_launcher(charge)
	heavy_cooldown = 0.88 + charge * 0.18
	_record_skin_progress()
	combo_window = 0.0
	combo_stage = 0
	if hero.has_method("play_combat_animation"):
		hero.call("play_combat_animation", "heavy", 0.85 + charge * 0.15)
	var target := _nearest_target(HEAVY_RANGE)
	if target != null:
		_damage_target(target, 34.0 + charge * 34.0, _knockback(target, 14.0 + charge * 9.0) + Vector3.UP * (3.0 + charge * 5.0))
		_add_rage(22.0 + charge * 10.0)
		_feedback(0.22 + charge * 0.18, 0.58 + charge * 0.38, 0.10 + charge * 0.12)
	return true

func geyser_launcher(charge_ratio: float = 0.0) -> bool:
	if hero == null or heavy_cooldown > 0.0:
		return false
	var charge := clampf(charge_ratio, 0.0, 1.0)
	heavy_cooldown = 0.92 + charge * 0.18
	combo_window = 0.0
	combo_stage = 0
	air_combo_window = AIR_COMBO_WINDOW
	air_combo_count = 0
	_record_skin_progress()
	if hero.has_method("play_combat_animation"):
		hero.call("play_combat_animation", "geyser", 1.0)
	var target := _nearest_target(HEAVY_RANGE)
	if target != null:
		var launch_impulse := _knockback(target, 12.0 + charge * 3.0) + Vector3.UP * (16.0 + charge * 4.0)
		_damage_target(target, 36.0 + charge * 12.0, launch_impulse)
		_add_rage(24.0 + charge * 6.0)
	hero.velocity.y = maxf(hero.velocity.y, 7.8 + charge * 1.2)
	_feedback(0.30, 0.92, 0.14)
	return true

func air_juggle_attack() -> bool:
	if hero == null or air_combo_window <= 0.0 or light_cooldown > 0.0:
		return false
	var target := _nearest_target(LIGHT_RANGE + 1.5)
	if target == null:
		return false
	air_combo_count += 1
	light_cooldown = 0.16
	air_combo_window = maxf(air_combo_window, 0.72)
	var juggle_scale := float(mini(air_combo_count, 4))
	var impulse := _knockback(target, 5.0 + juggle_scale) + Vector3.UP * (4.5 + juggle_scale)
	_damage_target(target, 13.0 + juggle_scale * 3.0, impulse)
	hero.velocity.y = maxf(hero.velocity.y, 1.4)
	if hero.has_method("play_combat_animation"):
		hero.call("play_combat_animation", "air_juggle", 0.82)
	_add_rage(6.0)
	_feedback(0.16, 0.48, 0.075)
	return true

func boost_dash_cancel() -> bool:
	if hero == null or not defense_action_available(dodge_timer, parry_timer) or air_combo_window <= 0.0 or air_dash_cooldown > 0.0:
		return false
	var direction := -hero.global_basis.z
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		direction = Vector3.FORWARD
	direction = direction.normalized()
	var current_speed := Vector2(hero.velocity.x, hero.velocity.z).length()
	var dash_speed := maxf(current_speed, 18.0)
	hero.velocity.x = direction.x * dash_speed
	hero.velocity.z = direction.z * dash_speed
	hero.velocity.y = maxf(hero.velocity.y, 2.0)
	air_dash_cooldown = AIR_DASH_COOLDOWN
	air_combo_window = maxf(air_combo_window, 1.25)
	dodge_timer = 0.16
	if hero.has_method("play_combat_animation"):
		hero.call("play_combat_animation", "dash_cancel", 0.9)
	_feedback(0.18, 0.66, 0.10)
	return true


func dodge() -> bool:
	if hero == null or not defense_action_available(dodge_timer, parry_timer):
		return false
	if not hero.is_on_floor() and air_combo_window > 0.0:
		return boost_dash_cancel()
	if dodge_cooldown > 0.0:
		return false
	dodge_cooldown = 0.9
	_record_skin_progress()
	dodge_timer = 0.34
	var direction := -hero.global_basis.z
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		direction = Vector3.FORWARD
	direction = direction.normalized()
	hero.velocity.x = direction.x * 15.0
	hero.velocity.z = direction.z * 15.0
	hero.velocity.y = maxf(hero.velocity.y, 2.0)
	_feedback(0.12, 0.42, 0.09)
	return true


func start_parry() -> bool:
	if hero == null or not defense_action_available(dodge_timer, parry_timer):
		return false
	parry_timer = 0.28
	_record_skin_progress()
	_feedback(0.16, 0.34, 0.075)
	return true

func is_invulnerable() -> bool:
	return dodge_timer > 0.0 or parry_timer > 0.0

func on_parry_success(attacker: Node3D) -> void:
	parry_timer = 0.0
	_add_rage(35.0)
	_record_skin_progress()
	if attacker != null:
		if attacker.has_method("receive_parry_stagger"):
			attacker.call("receive_parry_stagger")
		# A timed parry now converts defence into a short, forceful counter-hit.
		_damage_target(attacker, 26.0, _knockback(attacker, 11.0) + Vector3.UP * 4.0)
	if hero != null:
		hero.velocity += -hero.global_basis.z * 2.0
	_feedback(0.28, 0.92, 0.16)

func start_air_slam() -> bool:
	if hero == null or slam_pending or (not hero.flying and hero.is_on_floor()):
		return false
	# A slam interrupts charging; never let a held heavy attack leak into post-landing combat.
	heavy_charge_active = false
	heavy_charge_time = 0.0
	slam_pending = true
	air_combo_window = 0.0
	air_combo_count = 0
	hero.flying = false
	hero.velocity.y = -34.0
	return true


func notify_landing() -> void:
	if slam_pending:
		resolve_slam_on_landing()

func resolve_slam_on_landing() -> void:
	if not slam_pending or hero == null:
		return
	slam_pending = false
	var hit_count := 0
	for node in get_tree().get_nodes_in_group("training_targets"):
		if node is Node3D and hero.global_position.distance_to(node.global_position) <= SLAM_RADIUS:
			_damage_target(node, 38.0, _knockback(node, 18.0) + Vector3.UP * 8.0)
			_add_rage(18.0)
			hit_count += 1
	_spawn_slam_crater()
	if hit_count > 0:
		hero.velocity.y = maxf(hero.velocity.y, 8.5)
	_feedback(0.30, 0.92, 0.18)

func _spawn_slam_crater() -> void:
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	if scene_root == null:
		return
	var crater := MeshInstance3D.new()
	crater.name = "CombatSlamCrater"
	crater.add_to_group("combat_slam_craters")
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.82
	ring_mesh.outer_radius = 1.12
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 8
	crater.mesh = ring_mesh
	crater.rotation_degrees.x = 90.0
	var crater_material := _slam_crater_material()
	crater.material_override = crater_material
	crater.scale = Vector3.ONE * 0.55
	scene_root.add_child(crater)
	crater.global_position = hero.global_position + Vector3.UP * 0.045
	var tween: Tween = crater.create_tween()
	tween.set_parallel(true)
	tween.tween_property(crater, "scale", Vector3.ONE * 2.25, 0.34)
	tween.tween_property(crater_material, "albedo_color:a", 0.0, 0.34)
	tween.chain().tween_callback(Callable(crater, "queue_free"))

func _slam_crater_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.12, 0.72, 1.0, 0.82)
	material.emission_enabled = true
	material.emission = Color(0.10, 0.58, 1.0)
	return material


func cycle_ability() -> int:
	selected_ability = (selected_ability + 1) % ABILITY_NAMES.size()
	return selected_ability

func activate_ability() -> bool:
	if hero == null or ability_cooldown > 0.0:
		return false
	ability_cooldown = 2.5
	match selected_ability:
		0:
			for node in get_tree().get_nodes_in_group("training_targets"):
				if node is Node3D and hero.global_position.distance_to(node.global_position) <= ABILITY_RADIUS:
					_damage_target(node, 35.0, _knockback(node, 12.0) + Vector3.UP * 2.0)
					_add_rage(12.0)
		1:
			var target := _nearest_target(7.0)
			if target != null:
				_damage_target(target, 48.0, _knockback(target, 18.0) + Vector3.UP * 5.0)
				_add_rage(18.0)
		2:
			surge_timer = 4.0
			if hero.velocity.length() < 18.0:
				hero.velocity += -hero.global_basis.z * 10.0
			_add_rage(10.0)
	return true

func rage_finisher() -> bool:
	if hero == null or rage < 100.0 or finisher_cooldown > 0.0:
		return false
	var target := _nearest_target(FINISHER_RADIUS)
	if target == null:
		return false
	finisher_cooldown = 1.5
	if hero.has_method("play_combat_animation"):
		hero.call("play_combat_animation", "finisher", 1.0)
	rage = 0.0
	_damage_target(target, 72.0, _knockback(target, 24.0) + Vector3.UP * 10.0)
	_feedback(0.42, 1.0, 0.24)
	return true

func _nearest_target(max_distance: float) -> Node3D:
	_last_target_scan_count = 0
	_last_target_line_of_sight_queries = 0
	if hero == null or max_distance <= 0.0:
		return null
	var nearest: Node3D
	var aim_strength := Input.get_action_strength("aim")
	var precision_strength := Input.get_action_strength("precision_aim")
	var aiming := aim_strength >= 0.2
	var range_limit := max_distance * (1.75 if aiming else 1.0)
	var camera_node := hero.get_node_or_null("CameraPivot/Camera3D") as Camera3D
	var aim_forward: Vector3 = -camera_node.global_basis.z if camera_node != null else -hero.global_basis.z
	var minimum_aim_dot := 0.78 if precision_strength >= 0.7 else 0.35
	var nearest_score := range_limit
	var close_assist_distance := minf(range_limit, max_distance * 0.58)
	var close_assist_target: Node3D
	var flat_forward := Vector3(aim_forward.x, 0.0, aim_forward.z).normalized()
	for node in get_tree().get_nodes_in_group("training_targets"):
		if _last_target_scan_count >= MAX_TARGETS_SCANNED:
			break
		_last_target_scan_count += 1
		if not node is Node3D or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var target := node as Node3D
		var offset: Vector3 = target.global_position - hero.global_position
		var distance: float = offset.length()
		if distance > range_limit:
			continue

		# Preserve close-range assist for nearby targets, but defer visibility rays
		# until a candidate could actually be selected or become the fallback.
		var visibility_checked := false
		var visible := false
		if not aiming and distance <= close_assist_distance:
			visibility_checked = true
			visible = _has_target_line_of_sight(target)
			if visible:
				close_assist_distance = distance
				close_assist_target = target

		var flat_offset := Vector3(offset.x, 0.0, offset.z)
		var alignment := 1.0
		if flat_offset.length_squared() > 0.001:
			alignment = flat_forward.dot(flat_offset.normalized())
		if aiming and alignment < minimum_aim_dot:
			continue
		if not aiming and alignment < TARGET_FRONT_DOT_MIN:
			continue
		var alignment_penalty := 1.0 - maxf(alignment, 0.0) * (0.18 if not aiming else 0.08)
		var is_locked_target := not aiming and _target_lock_remaining > 0.0 and target.get_instance_id() == _last_target_instance_id
		var score := distance * alignment_penalty * (TARGET_LOCK_SCORE_MULTIPLIER if is_locked_target else 1.0)
		if score >= nearest_score:
			continue
		if not visibility_checked:
			visible = _has_target_line_of_sight(target)
		if not visible:
			continue
		nearest = target
		nearest_score = score
	if nearest == null and not aiming:
		nearest = close_assist_target
	if nearest != null:
		_last_target_instance_id = nearest.get_instance_id()
		_target_lock_remaining = TARGET_LOCK_HOLD_SECONDS
	return nearest

func get_targeting_diagnostics() -> Dictionary:
	return {
		"targets_scanned": _last_target_scan_count,
		"line_of_sight_rays": _last_target_line_of_sight_queries,
		"target_scan_limit": MAX_TARGETS_SCANNED
	}

func _has_target_line_of_sight(target: Node3D) -> bool:
	if hero == null or target == null or not is_instance_valid(target):
		return false
	var world := hero.get_world_3d()
	if world == null or hero.collision_mask == 0:
		return true
	var ray_origin := hero.global_position + Vector3.UP * 1.15
	var ray_target := target.global_position + Vector3.UP * 0.9
	if ray_origin.distance_squared_to(ray_target) <= 0.04:
		return true
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_target, hero.collision_mask, [hero.get_rid()])
	query.collide_with_areas = true
	_last_target_line_of_sight_queries += 1
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider_value: Variant = hit.get("collider", null)
	if collider_value == target:
		return true
	if collider_value is Node and target.is_ancestor_of(collider_value as Node):
		return true
	return false

func _knockback(target: Node3D, strength: float) -> Vector3:
	var direction := target.global_position - hero.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		direction = -hero.global_basis.z
	return direction.normalized() * strength

func _damage_target(target: Node3D, amount: float, impulse: Vector3) -> void:
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion() or not target.has_method("take_damage"):
		return
	var safe_damage := clampf(amount, 0.0, MAX_DAMAGE_PER_HIT)
	var safe_impulse := impulse.limit_length(MAX_KNOCKBACK_PER_HIT)
	target.call("take_damage", safe_damage, safe_impulse)
	# Keep impact feel attached to confirmed hits, not attack button presses or whiffs.
	var camera_director := get_tree().get_first_node_in_group("flight_camera_director")
	if camera_director != null and camera_director.has_method("receive_combat_impact"):
		camera_director.call("receive_combat_impact", safe_impulse, safe_damage)
	var effect_pool := get_tree().get_first_node_in_group("combat_effect_pool")
	if effect_pool != null:
		effect_pool.call("spawn_impact", target.global_position + Vector3.UP * 0.12, clampf(safe_damage / 72.0, 0.5, 1.5))

func _add_rage(amount: float) -> void:
	if not is_finite(amount):
		return
	rage = clampf(rage + clampf(amount, 0.0, 100.0), 0.0, 100.0)

func _feedback(weak: float, strong: float, duration: float) -> void:
	var feedback := get_node_or_null("/root/ControllerFeedback")
	if feedback != null:
		var priority := 3 if strong >= 0.90 else (2 if strong >= 0.62 else (1 if strong >= 0.30 else 0))
		feedback.call("pulse", weak, strong, duration, priority)

func get_status_text() -> String:
	var combo_label := "AIR %d" % air_combo_count if air_combo_window > 0.0 and air_combo_count > 0 else ("COMBO %d" % combo_stage if combo_stage > 0 else "COMBO --")
	var defense_label := "DODGE" if dodge_timer > 0.0 else ("PARRY" if parry_timer > 0.0 else "READY")
	var surge_label := "SURGE %.1fs" % surge_timer if surge_timer > 0.0 else "SURGE --"
	return "%s   RAGE %03d%%\n%s   %s   %s" % [combo_label, roundi(rage), ABILITY_NAMES[selected_ability], defense_label, surge_label]

func _record_skin_progress() -> void:
	if hero != null:
		var skins := hero.get_node_or_null("SkinUnlockSystem")
		if skins != null:
			skins.call("record_combat_action")
