extends Node
## Owns menu focus and cancel input; gameplay input is deliberately separate.
signal back_requested

func focus_buttons(buttons: Array[Button]) -> void:
	for index in buttons.size():
		var button := buttons[index]
		var previous := buttons[(index - 1 + buttons.size()) % buttons.size()]
		var following := buttons[(index + 1) % buttons.size()]
		button.focus_neighbor_top = button.get_path_to(previous)
		button.focus_neighbor_bottom = button.get_path_to(following)
		button.focus_neighbor_left = button.get_path_to(previous)
		button.focus_neighbor_right = button.get_path_to(following)
		button.focus_previous = button.get_path_to(previous)
		button.focus_next = button.get_path_to(following)
	if not buttons.is_empty():
		buttons[0].grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
