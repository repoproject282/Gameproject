extends Node
## Small, optional gamepad haptics service. Safely does nothing without a connected pad.
var last_device_id := -1
var _pulse_remaining := 0.0
var _weak_magnitude := 0.0
var _strong_magnitude := 0.0
var _pulse_active := false

func _enter_tree() -> void:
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
		last_device_id = -1
	_refresh_device()

func _refresh_device() -> void:
	var devices := Input.get_connected_joypads()
	var next_device := int(devices[0]) if not devices.is_empty() else -1
	if next_device == last_device_id:
		return
	_stop_active_pulse()
	last_device_id = next_device
	_clear_pulse_state()

func _clear_pulse_state() -> void:
	_pulse_remaining = 0.0
	_weak_magnitude = 0.0
	_strong_magnitude = 0.0
	_pulse_active = false

func _stop_active_pulse() -> void:
	if _pulse_active and last_device_id >= 0:
		Input.stop_joy_vibration(last_device_id)
	_pulse_active = false

func has_controller() -> bool:
	_refresh_device()
	return last_device_id >= 0

func pulse(weak_magnitude: float, strong_magnitude: float, duration: float) -> bool:
	_refresh_device()
	if last_device_id < 0:
		return false
	_weak_magnitude = maxf(_weak_magnitude, clampf(weak_magnitude, 0.0, 1.0))
	_strong_magnitude = maxf(_strong_magnitude, clampf(strong_magnitude, 0.0, 1.0))
	_pulse_remaining = maxf(_pulse_remaining, clampf(duration, 0.02, 1.0))
	Input.start_joy_vibration(last_device_id, _weak_magnitude, _strong_magnitude, _pulse_remaining)
	_pulse_active = true
	return true

func stop() -> void:
	_refresh_device()
	_stop_active_pulse()
	_clear_pulse_state()
