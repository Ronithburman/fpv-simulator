class_name FlightInputSelector
extends VBoxContainer
var session: PlayableFlightSession
var device_picker: OptionButton
var profile_picker: OptionButton
var message: Label
var paths: Array[String] = []

func _ready() -> void:
	theme = preload("res://ui/themes/thrustarc_theme.tres")
	var title := Label.new()
	title.text = "FLIGHT INPUT — explicit selection required"
	add_child(title)
	device_picker = OptionButton.new()
	add_child(device_picker)
	profile_picker = OptionButton.new()
	add_child(profile_picker)
	for caption in ["Refresh devices / profiles", "Use selected radio + profile", "Use keyboard"]:
		var button := Button.new()
		button.text = caption
		add_child(button)
		button.pressed.connect(_action.bind(caption))
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.text = "Choose the profile calibrated for this radio. Names/GUIDs do not prove identity."
	add_child(message)
	refresh()

func refresh() -> void:
	device_picker.clear()
	device_picker.add_item("Select connected radio", -1)
	var devices := RadioFlightInput.connected_devices()
	for id in devices:
		device_picker.add_item("%s [ID %d]" % [devices[id].name,id], id)
	profile_picker.clear()
	profile_picker.add_item("Select saved calibration", -1)
	paths = RadioProfileStore.list_profiles()
	for index in paths.size():
		var profile := RadioProfileStore.load_profile(paths[index])
		if not profile.is_empty():
			profile_picker.add_item("%s [%s]" % [profile.name,paths[index].get_file().left(8)],index)

func _action(caption: String) -> void:
	if caption.begins_with("Refresh"):
		refresh()
		return
	if caption == "Use keyboard":
		message.text = "Keyboard selected" if session.select_keyboard() else "Disarm before changing source"
		return
	var index := profile_picker.get_selected_id()
	if device_picker.selected <= 0 or profile_picker.selected <= 0 or index < 0:
		message.text = "Select both a device and its calibration profile."
		return
	var profile := RadioProfileStore.load_profile(paths[index])
	var success := session.select_radio(device_picker.get_selected_id(), profile, RadioFlightInput.connected_devices())
	message.text = "Radio selected; resume, verify throttle minimum, then Space to arm." if success else "Rejected: disarm, check device/profile, and reselect."
