extends Node
signal controller_state_changed(connected: bool, device_id: int)
## Small, optional gamepad haptics service with priority-aware pulse arbitration.
const SETTINGS_PATH := "user://controller_haptics.cfg"

var last_device_id := -1
var _pulse_remaining := 0.0
var _weak_magnitude := 0.0
var _strong_magnitude := 0.0
var _pulse_active := false
var _pulse_priority := 0
var _enabled := true
var _intensity_scale := 1.0

func _enter_tree() -> void:
	_load_preference_settings()
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_refresh_device()

func _exit_tree() -> void:
	_stop_active_pulse()
	_clear_pulse_state()
	last_device_id = -1
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)

func _process(delta: float) -> void:
	if _pulse_remaining <= 0.0:
		return
	_pulse_remaining = maxf(0.0, _pulse_remaining - delta)
	if _pulse_remaining <= 0.0:
		_stop_active_pulse()
		_clear_pulse_state()

static func should_stop_haptics_for_disconnect(disconnected_device_id: int, tracked_device_id: int) -> bool:
	return disconnected_device_id >= 0 and disconnected_device_id == tracked_device_id

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and should_stop_haptics_for_disconnect(device, last_device_id):
		if _pulse_active:
			Input.stop_joy_vibration(device)
		_clear_pulse_state()
	_refresh_device()

func _refresh_device() -> void:
	var devices := Input.get_connected_joypads()
	var next_device := int(devices[0]) if not devices.is_empty() else -1
	if next_device == last_device_id:
		return
	_stop_active_pulse()
	last_device_id = next_device
	_clear_pulse_state()
	controller_state_changed.emit(last_device_id >= 0, last_device_id)

func _clear_pulse_state() -> void:
	_pulse_remaining = 0.0
	_weak_magnitude = 0.0
	_strong_magnitude = 0.0
	_pulse_active = false
	_pulse_priority = 0

func _stop_active_pulse() -> void:
	if _pulse_active and last_device_id >= 0:
		Input.stop_joy_vibration(last_device_id)
	_pulse_active = false

func has_controller() -> bool:
	_refresh_device()
	return last_device_id >= 0

static func scale_vibration_magnitude(magnitude: float, intensity: float) -> float:
	return clampf(magnitude, 0.0, 1.0) * clampf(intensity, 0.0, 1.0)

func set_haptics_intensity(intensity: float) -> void:
	var next_intensity := clampf(intensity, 0.0, 1.0)
	if is_equal_approx(next_intensity, _intensity_scale):
		return
	_intensity_scale = next_intensity
	# Stop the previous waveform rather than letting its old strength outlive the preference change.
	_stop_active_pulse()
	_clear_pulse_state()
	_save_preference_settings()

func get_haptics_intensity() -> float:
	return _intensity_scale

static func priority_for_strength(strength: float) -> int:
	if strength >= 0.90:
		return 3
	if strength >= 0.62:
		return 2
	if strength >= 0.30:
		return 1
	return 0

static func should_replace_active_pulse(current_priority: int, current_strength: float, requested_priority: int, requested_strength: float) -> bool:
	return requested_priority > current_priority or (requested_priority == current_priority and requested_strength >= current_strength) or requested_strength >= current_strength + 0.12

func set_haptics_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if not _enabled:
		_stop_active_pulse()
		_clear_pulse_state()
	_save_preference_settings()

func is_haptics_enabled() -> bool:
	return _enabled

func get_haptics_state() -> Dictionary:
	return {
		"enabled": _enabled,
		"intensity": _intensity_scale,
		"connected": last_device_id >= 0,
		"device_id": last_device_id,
		"pulse_active": _pulse_active,
		"pulse_priority": _pulse_priority,
		"remaining_seconds": _pulse_remaining
	}

func pulse(weak_magnitude: float, strong_magnitude: float, duration: float, priority: int = -1) -> bool:
	_refresh_device()
	if not _enabled or last_device_id < 0:
		return false
	var requested_weak := scale_vibration_magnitude(weak_magnitude, _intensity_scale)
	var requested_strong := scale_vibration_magnitude(strong_magnitude, _intensity_scale)
	var requested_strength := maxf(requested_weak, requested_strong)
	if requested_strength <= 0.0:
		return false
	var requested_priority := priority_for_strength(requested_strength) if priority < 0 else clampi(priority, 0, 3)
	var requested_duration := clampf(duration, 0.02, 1.0)
	if _pulse_active and not should_replace_active_pulse(_pulse_priority, maxf(_weak_magnitude, _strong_magnitude), requested_priority, requested_strength):
		# Weak incidental hits may extend the tail briefly, but cannot overwrite a stronger parry/heavy pulse.
		_pulse_remaining = maxf(_pulse_remaining, minf(requested_duration, 0.075))
		return true
	_weak_magnitude = requested_weak
	_strong_magnitude = requested_strong
	_pulse_priority = requested_priority
	_pulse_remaining = requested_duration
	Input.start_joy_vibration(last_device_id, _weak_magnitude, _strong_magnitude, _pulse_remaining)
	_pulse_active = true
	return true

func stop() -> void:
	_refresh_device()
	_stop_active_pulse()
	_clear_pulse_state()

func _load_preference_settings() -> void:
	var config := ConfigFile.new()
	var load_error := config.load(SETTINGS_PATH)
	if load_error != OK:
		if load_error != ERR_FILE_NOT_FOUND:
			push_warning("Controller haptics settings could not be loaded: " + error_string(load_error))
		return
	_enabled = bool(config.get_value("feedback", "enabled", true))
	_intensity_scale = clampf(float(config.get_value("feedback", "intensity", 1.0)), 0.0, 1.0)

func _save_preference_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("feedback", "enabled", _enabled)
	config.set_value("feedback", "intensity", _intensity_scale)
	var save_error := config.save(SETTINGS_PATH)
	if save_error != OK:
		push_warning("Controller haptics settings could not be saved: " + error_string(save_error))
