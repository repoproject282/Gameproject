extends Node
class_name CombatAnimationCombo
## Small animation-driven combo sequencer. Clips are supplied by a rig-specific AnimationPlayer.

signal combo_step_started(step: int, animation_name: String)
signal combo_finished
signal combo_rejected(reason: String)

@export var animation_player_path: NodePath
@export var attack_clip_names: PackedStringArray = ["Punch_jab_left_2", "Punch_cross_right_2", "Punch_hook_right_2"]
@export_range(0.0, 1.0, 0.01) var chain_open_ratio := 0.42
@export_range(0.0, 1.0, 0.01) var chain_close_ratio := 0.88
@export var playback_speed := 1.0

var _player: AnimationPlayer
var _step := -1
var _chain_queued := false
var _active := false

func _ready() -> void:
	_player = get_node_or_null(animation_player_path) as AnimationPlayer
	if _player == null:
		push_warning("CombatAnimationCombo: AnimationPlayer path is not wired.")

func start_combo() -> bool:
	if _active:
		return queue_next_attack()
	if not _validate_clips():
		combo_rejected.emit("Required combo clips are missing.")
		return false
	_step = 0
	_chain_queued = false
	_active = true
	_play_step()
	return true

func queue_next_attack() -> bool:
	if not _active:
		return start_combo()
	var progress := _current_progress()
	if progress < chain_open_ratio or progress > chain_close_ratio:
		combo_rejected.emit("Attack input outside chain window.")
		return false
	_chain_queued = true
	return true

func cancel_combo() -> void:
	_active = false
	_chain_queued = false
	_step = -1

func _process(_delta: float) -> void:
	if not _active or _player == null:
		return
	var progress := _current_progress()
	if _chain_queued and progress >= chain_close_ratio:
		_chain_queued = false
		_step += 1
		if _step >= attack_clip_names.size():
			cancel_combo()
			combo_finished.emit()
			return
		_play_step()
	elif not _chain_queued and progress >= 1.0:
		cancel_combo()
		combo_finished.emit()

func _play_step() -> void:
	if _player == null or _step < 0 or _step >= attack_clip_names.size():
		cancel_combo()
		return
	var clip := attack_clip_names[_step]
	_player.play(clip, 0.04, playback_speed)
	combo_step_started.emit(_step, clip)

func _current_progress() -> float:
	if _player == null or not _player.is_playing():
		return 1.0
	var length := _player.current_animation_length
	if length <= 0.0:
		return 1.0
	return clampf(_player.current_animation_position / length, 0.0, 1.0)

func _validate_clips() -> bool:
	if _player == null or attack_clip_names.size() < 2:
		return false
	for clip in attack_clip_names:
		if not _player.has_animation(clip):
			return false
	return true
