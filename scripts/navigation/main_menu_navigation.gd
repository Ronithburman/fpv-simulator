extends Node
## Routes the menu only. Future gameplay scenes can replace these destinations.
const DESTINATIONS := {
	&"race": ["RACE", "Race is not implemented yet.\nFuture destination: time trials, gates and local personal bests."],
	&"flight_school": ["FLIGHT SCHOOL", "Flight School is not implemented yet.\nFuture destination: guided lessons and flight practice."],
	&"drone_workshop": ["DRONE WORKSHOP", "Drone Workshop is not implemented yet.\nFuture destination: drone presets, rates and camera setup."],
	&"settings": ["SETTINGS", "Settings are not implemented yet.\nFuture destination: graphics, audio and simulator preferences."],
	&"configure_controller": ["CONFIGURE CONTROLLER", "Controller configuration is not implemented yet.\nThis build detects connected devices only. Detection does not mean a device is calibrated or flight-ready."],
}
var last_action: StringName = &"free_flight"
var transitioning := false
@onready var view = $"../MenuLayer/MainMenuView"
@onready var menu_input = $"../MenuInput"
@onready var controller_status = $"../ControllerStatus"

func _ready() -> void:
	view.action_requested.connect(navigate)
	view.back_requested.connect(return_home)
	menu_input.back_requested.connect(return_home)
	controller_status.status_changed.connect(view.set_controller_status)
	controller_status.refresh()
	menu_input.focus_buttons(view.menu_buttons())

func navigate(action: StringName) -> void:
	if transitioning:
		return
	if action == &"free_flight":
		transitioning = true
		_launch_flight.call_deferred()
		return
	if action == &"exit":
		get_tree().quit()
		return
	if not DESTINATIONS.has(action):
		return
	last_action = action
	var content: Array = DESTINATIONS[action]
	view.show_destination(content[0], content[1])
	var destination_buttons: Array[Button] = [view.back_button]
	menu_input.focus_buttons(destination_buttons)

func _launch_flight() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/flight/playable_flight_session.tscn")
	if error != OK:
		transitioning = false
		push_error("Unable to open Free Flight: %s" % error)

func return_home() -> void:
	if not view.destination.visible:
		return
	view.show_home()
	menu_input.focus_buttons(view.menu_buttons())
	for button in view.menu_buttons():
		if StringName(button.get_meta("action")) == last_action:
			button.grab_focus()
