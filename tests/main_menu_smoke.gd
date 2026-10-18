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
		if button.get_meta("action") in [&"exit", &"free_flight"]:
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
	buttons[1].pressed.emit()
	event = InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	check(view.home.visible, "Escape returns home")
	var no_devices: Array[int] = []
	check(menu.get_node("ControllerStatus").describe_devices(no_devices).begins_with("NO CONTROLLER"), "No-device status is accurate")
	for size in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1600, 1000), Vector2i(2560, 1080)]:
		root.size = size
		await process_frame
		await process_frame
		# Test against the actual viewport, not just children against their parent.
		var viewport_rect := root.get_visible_rect()
		check(view.get_global_rect().is_equal_approx(viewport_rect), "UI root fills the logical viewport at %s" % size)
		var screen_rect: Rect2 = view.get_viewport_transform() * view.get_global_rect()
		check(screen_rect.is_equal_approx(Rect2(Vector2.ZERO, Vector2(size))), "UI covers every physical viewport edge at %s" % size)
		var content: Control = view.get_node("ContentMargin")
		check(is_equal_approx(content.position.x, 80.0), "Navigation retains the left safe margin")
		check(is_equal_approx(content.position.y, 64.0), "Navigation retains the top safe margin")
		for button in buttons:
			check(view.get_global_rect().encloses(button.get_global_rect()), "Button fits viewport at %s" % size)
		var footer: Control = view.get_node("%FooterStrip")
		check(is_equal_approx(footer.size.y, 104.0), "Footer stays 104 reference pixels high")
		check(is_equal_approx(footer.size.x, view.size.x), "Footer spans full viewport width")
		check(is_equal_approx(footer.get_global_rect().end.y, view.get_global_rect().end.y), "Footer meets viewport bottom")
		check(not view.get_node("%BuildVersion").text.is_empty(), "Build version has an honest fallback")
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			var capture := root.get_texture().get_image()
			check(capture.get_size() == size, "Capture uses actual viewport dimensions")
			# Top corners contain the WorldEnvironment, bottom corners the full-width footer.
			var environment = menu.get_node("MenuBackground/Environment").environment
			var background_color: Color = environment.background_color
			var footer_color: Color = footer.get_theme_stylebox("panel").bg_color
			for x in [0, size.x - 1]:
				check(colors_close(capture.get_pixel(x, 0), background_color), "Background reaches top corner at %s" % size)
				check(colors_close(capture.get_pixel(x, size.y - 1), footer_color), "Footer reaches bottom corner at %s" % size)
			capture.save_png("res://.godot/menu-%dx%d.png" % [size.x, size.y])
		buttons[6].grab_focus()
		await process_frame
		await process_frame
		check(buttons[6].get_node("FocusIndicator").visible, "Footer shortcut has a visible focus indicator")
		check(not buttons[0].get_node("FocusIndicator").visible, "Inactive action clears focus indicator")
		check(footer.get_global_rect().encloses(buttons[6].get_global_rect()), "Focused controller shortcut fits footer")
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/menu-footer-focus-%dx%d.png" % [size.x, size.y])
		buttons[0].grab_focus()
	if failures.is_empty():
		print("PASS: main menu smoke tests")
	else:
		print("FAIL: %d checks" % failures.size())
	if failures.is_empty():
		# The real Exit button must terminate this process successfully.
		buttons[5].pressed.emit()
	else:
		quit(1)

func colors_close(actual: Color, expected: Color) -> bool:
	return absf(actual.r - expected.r) < 0.03 and absf(actual.g - expected.g) < 0.03 and absf(actual.b - expected.b) < 0.03 and actual.a > 0.99
