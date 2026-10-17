extends SceneTree
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	check(packed != null, "Startup scene must load")
	if packed == null:
		quit(1)
		return
	var menu := packed.instantiate()
	root.add_child(menu)
	await process_frame
	var view = menu.get_node("MenuLayer/MainMenuView")
	var buttons: Array[Button] = view.menu_buttons()
	check(buttons.size() == 7, "Expected six actions and controller shortcut")
	check(root.gui_get_focus_owner() == buttons[0], "Free Flight gets initial focus")
	for index in buttons.size():
		var button := buttons[index]
		check(button.get_node(button.focus_next) == buttons[(index + 1) % buttons.size()], "Tab order must wrap")
		check(button.get_node(button.focus_neighbor_bottom) == buttons[(index + 1) % buttons.size()], "Arrow order must wrap")
		if button.get_meta("action") == &"exit":
			continue
		button.pressed.emit()
		await process_frame
		check(view.destination.visible and not view.home.visible, "Action opens destination")
		check(root.gui_get_focus_owner() == view.back_button, "Destination focuses Back")
		check("not implemented yet" in view.get_node("%DestinationDescription").text, "Destination is honest")
		view.back_button.pressed.emit()
		check(view.home.visible and not view.destination.visible, "Back restores home")
		check(root.gui_get_focus_owner() == button, "Back restores originating focus")
	var event := InputEventAction.new()
	event.action = &"ui_down"
	event.pressed = true
	buttons[0].grab_focus()
	Input.parse_input_event(event)
	await process_frame
	check(root.gui_get_focus_owner() == buttons[1], "Actual down input advances focus")
	buttons[0].pressed.emit()
	event = InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	check(view.home.visible, "Escape returns home")
	var no_devices: Array[int] = []
	check(menu.get_node("ControllerStatus").describe_devices(no_devices).begins_with("NO CONTROLLER"), "No-device status is accurate")
	for size in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = size
		await process_frame
		await process_frame
		for button in buttons:
			check(view.get_global_rect().encloses(button.get_global_rect()), "Button fits viewport at %s" % size)
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/menu-%dx%d.png" % [size.x, size.y])
	if failures.is_empty():
		print("PASS: main menu smoke tests")
	else:
		print("FAIL: %d checks" % failures.size())
	if failures.is_empty():
		# The real Exit button must terminate this process successfully.
		buttons[5].pressed.emit()
	else:
		quit(1)
