extends "res://scripts/input/diagnostics/radio_diagnostics_view.gd"
var calibration := RadioCalibration.new()
var profile_name: LineEdit
var channel_picker: OptionButton
var reverse: CheckBox
var deadzone: SpinBox
var status: Label
var preview: Label
var profiles: OptionButton
var paths: Array[String] = []
var message := "Select a device, then calibrate each channel."

func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color(0.07,0.08,0.085)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	super._ready()
	history.hide()
	theme = load("res://ui/themes/thrustarc_theme.tres")
	var column := identity.get_parent()
	column.get_child(0).text = "THRUSTARC — RADIO CALIBRATION / STAGE 7B"
	column.get_child(1).text = "CALIBRATED PREVIEW ONLY — NO FLIGHT OR ARMING CONNECTION"
	profile_name = LineEdit.new()
	profile_name.placeholder_text = "Profile name (e.g. My Boxer Mode 2)"
	column.add_child(profile_name)
	channel_picker = OptionButton.new()
	for channel in RadioProfile.CHANNELS:
		channel_picker.add_item(channel.capitalize())
	column.add_child(channel_picker)
	channel_picker.item_selected.connect(_channel_changed)
	add_label(column,"For each channel: Begin → move only that stick → Confirm → sweep full travel → center signed sticks → Finish.\nPositive directions: throttle high, yaw right, roll right, pitch nose-down (stick forward). Use Reverse if needed.",18)
	for caption in ["Begin axis detection","Confirm candidate axis","Capture released stick center","Finish channel"]:
		var button := Button.new()
		button.text = caption
		column.add_child(button)
		button.pressed.connect(_action.bind(caption))
	reverse = CheckBox.new()
	reverse.text = "Reverse this channel (may also change after Finish)"
	column.add_child(reverse)
	reverse.toggled.connect(func(value: bool):
		var channel: String = RadioProfile.CHANNELS[channel_picker.selected]
		if calibration.channels.has(channel):
			calibration.channels[channel].reverse = value)
	deadzone = SpinBox.new()
	deadzone.min_value = 0
	deadzone.max_value = 0.2
	deadzone.step = 0.005
	deadzone.value = 0.02
	column.add_child(deadzone)
	add_label(column,"Centered-axis deadzone (0–0.2 normalized); throttle always uses zero.",16)
	deadzone.value_changed.connect(func(value: float):
		var channel: String = RadioProfile.CHANNELS[channel_picker.selected]
		if calibration.channels.has(channel):
			calibration.channels[channel].deadzone = value if channel!="throttle" else 0.0)
	status = add_label(column,"",18)
	preview = add_label(column,"",18)
	for caption in ["Save new profile revision","Cancel calibration","Reset Calibration"]:
		var button := Button.new()
		button.text = caption
		column.add_child(button)
		button.pressed.connect(_action.bind(caption))
	profiles = OptionButton.new()
	column.add_child(profiles)
	var load_button := Button.new()
	load_button.text = "Load selected profile for explicitly selected device"
	column.add_child(load_button)
	load_button.pressed.connect(_load_selected)
	_refresh_profiles()
	_channel_changed(0)
	# Keep the inherited Close action after the calibration workflow.
	for child in column.get_children():
		if child is Button and child.text=="Close diagnostics":
			column.move_child(child,column.get_child_count()-1)
	_draw_text()

func _channel_changed(_index: int) -> void:
	calibration.detecting = false
	calibration.assigned = -1
	calibration.candidate = -1
	var channel: String = RadioProfile.CHANNELS[channel_picker.selected]
	calibration.channel = channel
	var c: Dictionary = calibration.channels.get(channel,{})
	reverse.button_pressed = c.get("reverse",false)
	deadzone.value = c.get("deadzone",0.02) if channel!="throttle" else 0
	deadzone.editable = channel!="throttle"

func _selected(index: int) -> void:
	calibration = RadioCalibration.new()
	message = "Device selected. Calibration/profile must be explicitly chosen again."
	super._selected(index)

func _connection(id: int, connected: bool) -> void:
	var was_selected := state.selected_id==id
	super._connection(id,connected)
	if was_selected:
		calibration = RadioCalibration.new()
		message = "Device connection changed: output invalid; reselect and recalibrate or explicitly load."
	_draw_text()

func _poll() -> void:
	super._poll()
	if state.selected_id>=0:
		calibration.sample(state.axes)

func hint() -> Dictionary:
	var d: Dictionary = state.devices.get(state.selected_id,{})
	var info: Dictionary = d.get("platform_info",{})
	var result := {"name":d.get("name",""),"guid":d.get("guid","")}
	for key in ["vendor_id","product_id","serial_number","raw_name"]:
		if info.has(key):
			result[key] = info[key]
	return result

func _action(caption: String) -> void:
	if caption=="Reset Calibration" or caption=="Cancel calibration":
		calibration = RadioCalibration.new()
		message = "Unsaved calibration cleared. Saved profiles preserved."
		if caption=="Cancel calibration":
			state.select_device(-1)
			picker.select(0)
		_draw_text()
		return
	if state.selected_id<0:
		message = "Select a connected device first."
		_draw_text()
		return
	match caption:
		"Begin axis detection":
			calibration.begin(RadioProfile.CHANNELS[channel_picker.selected],state.axes)
			message = "Move ONE stick axis through its range. Confirm the displayed candidate."
		"Confirm candidate axis":
			message = "Assigned. Sweep BOTH endpoints slowly, then capture released center for yaw/roll/pitch." if calibration.confirm() else "No clear candidate, or axis already assigned. Begin again and move only one axis."
		"Capture released stick center":
			message = "Center captured." if calibration.capture_center(state.axes) else "Assign a signed channel first. Throttle has no spring center."
		"Finish channel":
			message = "Channel captured. Choose the next channel; check Reverse/directions in preview." if calibration.finish(reverse.button_pressed,deadzone.value) else "Incomplete: confirm assignment, sweep endpoints and capture signed center."
		"Save new profile revision":
			var path := RadioProfileStore.save(calibration.profile(profile_name.text,hint()))
			message = "Saved: "+path if not path.is_empty() else "Save rejected: complete valid channels and profile name required, or storage failed."
			_refresh_profiles()
	_draw_text()

func _refresh_profiles() -> void:
	paths = RadioProfileStore.list_profiles()
	profiles.clear()
	for path in paths:
		var p := RadioProfileStore.load_profile(path)
		profiles.add_item("%s [%s]" % [p.get("name","CORRUPT/INCOMPATIBLE"),path.get_file().left(8)])

func _load_selected() -> void:
	if state.selected_id<0 or profiles.selected<0 or profiles.selected>=paths.size():
		message = "Explicitly select a connected device and a saved profile first."
	else:
		var p := RadioProfileStore.load_profile(paths[profiles.selected])
		if p.is_empty():
			message = "Corrupt/incompatible profile rejected."
		else:
			calibration = RadioCalibration.new()
			calibration.channels = p.channels.duplicate(true)
			profile_name.text = p.name
			_channel_changed(channel_picker.selected)
			message = "Loaded by explicit user choice. Confirm device and ALL directions/endpoints; identity hints are not proof of device match."
	_draw_text()

func _draw_text() -> void:
	super._draw_text()
	if status==null:
		return
	if state.selected_id>=0:
		identity.text = "Device ID %d | %s" % [state.selected_id,JSON.stringify(state.devices.get(state.selected_id,{}))]
		values.text = "Raw Godot axis index/value: " + JSON.stringify(state.axes)
	var result := RadioProfile.normalize(calibration.profile(profile_name.text,hint()),state.axes,state.selected_id>=0)
	status.text = "%s\nCandidate %d | assigned %d | captured min %s / center %s / max %s\nCompleted: %s" % [message,calibration.candidate,calibration.assigned,str(calibration.low) if is_finite(calibration.low) else "unset",str(calibration.center) if calibration.centered else "not captured / throttle unused",str(calibration.high) if is_finite(calibration.high) else "unset",str(calibration.channels.keys())]
	preview.text = "CALIBRATED PREVIEW ONLY — NO FLIGHT CONNECTION\n" + (JSON.stringify(result.values,"  ") if result.valid else "INVALID: "+result.reason)
