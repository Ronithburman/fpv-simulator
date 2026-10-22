class_name RadioFlightInput
extends RefCounted
## Poll snapshots are consumed once, at the current physics tick. No analog smoothing.
var devices := RadioDiagnosticState.new()
var profile: Dictionary = {}
var device_name := ""
var status := "Needs Selection"
var command: Dictionary = {"valid": false}
var last_tick := -1

func select(id: int, calibration: Dictionary, snapshot: Dictionary) -> bool:
	clear_selection()
	devices.replace_devices(snapshot)
	if not RadioProfile.errors(calibration).is_empty() or not devices.select_device(id):
		status = "Invalid device or profile"
		return false
	var saved_guid := str(calibration.device_hint.get("guid", ""))
	var connected_guid := str(snapshot[id].get("guid", ""))
	if not saved_guid.is_empty() and not connected_guid.is_empty() and saved_guid != connected_guid:
		clear_selection()
		status = "Invalid — profile GUID differs; recalibrate this device"
		return false
	profile = calibration.duplicate(true)
	device_name = str(snapshot[id].get("name", "Radio"))
	status = "Connected — awaiting physics sample"
	return true

func clear_selection() -> void:
	devices.select_device(-1)
	profile.clear()
	command = {"valid": false}
	last_tick = -1
	status = "Needs Selection"

func connection_changed(id: int, connected: bool) -> bool:
	var active := id == devices.selected_id
	devices.connection_changed(id, connected)
	if active:
		clear_selection()
		status = "Disconnected — explicitly reselect device and profile"
	return active

func sample(snapshot: Dictionary, tick: int) -> Dictionary:
	command = {"valid": false}
	if tick <= last_tick or snapshot.get("tick", -1) != tick:
		status = "Invalid — stale sample"
		return command
	last_tick = tick
	if devices.selected_id < 0:
		return command
	if not snapshot.get("devices", {}).has(devices.selected_id):
		connection_changed(devices.selected_id, false)
		return command
	var result := RadioProfile.normalize(profile, snapshot.get("raw", {}), true)
	if not result.valid:
		status = "Invalid — " + result.reason
		return command
	var v: Dictionary = result.values
	command = {"valid": true, "throttle": v.throttle, "sticks": Vector3(v.roll,v.pitch,v.yaw)}
	status = "Connected"
	return command

static func connected_devices() -> Dictionary:
	var result := {}
	for id in Input.get_connected_joypads():
		result[id] = {"name": Input.get_joy_name(id), "guid": Input.get_joy_guid(id)}
	return result

func poll(tick: int) -> Dictionary:
	var snapshot := connected_devices()
	var raw := {}
	if snapshot.has(devices.selected_id):
		for axis in JOY_AXIS_MAX:
			raw[axis] = Input.get_joy_axis(devices.selected_id, axis)
	return {"devices": snapshot, "raw": raw, "tick": tick}
