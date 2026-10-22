class_name RadioDiagnosticState
extends RefCounted
## Diagnostic data only. No flight commands, mappings or arming interface.
var devices: Dictionary = {}
var selected_id: int = -1
var axes: Dictionary = {}
var buttons: Dictionary = {}
var events: Array[String] = []

func log_event(message: String) -> void:
	events.append(message)
	if events.size() > 64:
		events.pop_front()

func replace_devices(snapshot: Dictionary) -> void:
	devices = snapshot.duplicate(true)
	if not devices.has(selected_id):
		select_device(-1)

func select_device(id: int) -> bool:
	axes.clear()
	buttons.clear()
	selected_id = id if devices.has(id) else -1
	return selected_id >= 0

func connection_changed(id: int, connected: bool, metadata: Dictionary = {}) -> void:
	# Invalidate even if the OS reuses a runtime ID for a different connection.
	if selected_id == id:
		select_device(-1)
	if connected:
		devices[id] = metadata.duplicate(true)
	else:
		devices.erase(id)
	log_event("Device %d %s: %s" % [id,"connected" if connected else "disconnected",str(metadata.get("name",""))])

func axis_update(id: int, axis: int, value: float) -> void:
	if id == selected_id and devices.has(id) and axis >= 0 and axis < JOY_AXIS_MAX and is_finite(value):
		axes[axis] = value

func button_update(id: int, index: int, pressed: bool) -> void:
	if id == selected_id and devices.has(id) and index >= 0 and index < JOY_BUTTON_MAX:
		buttons[index] = pressed

func input_event(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		axis_update(event.device,event.axis,event.axis_value)
	elif event is InputEventJoypadButton:
		button_update(event.device,event.button_index,event.pressed)
		if event.device == selected_id:
			log_event("Device %d button %d %s" % [event.device,event.button_index,"pressed" if event.pressed else "released"])
