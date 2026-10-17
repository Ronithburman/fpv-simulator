extends Node
## Detection only. No calibration or flight readiness is inferred.
signal status_changed(text: String)

func _ready() -> void:
	Input.joy_connection_changed.connect(_on_connection_changed)
	refresh()

func _on_connection_changed(_device: int, _connected: bool) -> void:
	refresh()

func refresh() -> void:
	var devices := Input.get_connected_joypads()
	status_changed.emit(describe_devices(devices))

func describe_devices(devices: Array[int]) -> String:
	if devices.is_empty():
		return "NO CONTROLLER DETECTED  /  Keyboard available"
	var device_name := Input.get_joy_name(devices[0])
	if device_name.is_empty():
		device_name = "Controller"
	return "%d DETECTED  /  %s  /  Not calibrated" % [devices.size(), device_name]
