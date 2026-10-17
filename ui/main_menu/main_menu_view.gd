extends Control
## Emits user intent; contains no scene routing or device polling.
signal action_requested(action: StringName)
signal back_requested

@onready var home: VBoxContainer = %Home
@onready var destination: VBoxContainer = %Destination
@onready var back_button: Button = %BackButton

func _ready() -> void:
	for button in menu_buttons():
		button.pressed.connect(func(): action_requested.emit(StringName(button.get_meta("action"))))
	back_button.pressed.connect(func(): back_requested.emit())

func menu_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child in %Actions.get_children():
		if child is Button:
			buttons.append(child)
	buttons.append(%ConfigureController)
	return buttons

func show_destination(title: String, description: String) -> void:
	home.hide()
	%ConfigureController.hide()
	destination.show()
	%DestinationTitle.text = title
	%DestinationDescription.text = description

func show_home() -> void:
	destination.hide()
	%ConfigureController.show()
	home.show()

func set_controller_status(text: String) -> void:
	%ControllerStatus.text = text
