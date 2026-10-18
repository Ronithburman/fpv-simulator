extends SceneTree
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	call_deferred("run")
func action(name: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func key(code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func count_bodies(node: Node) -> int:
	var count := 1 if node is RigidBody3D else 0
	for child in node.get_children():
		count += count_bodies(child)
	return count
func run() -> void:
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	for mode in ["keyboard","mouse","keyboard"]:
		var menu := current_scene
		var view = menu.get_node("MenuLayer/MainMenuView")
		var button: Button = view.menu_buttons()[0]
		check(root.gui_get_focus_owner()==button,"Free Flight focus restored")
		if mode == "keyboard":
			action(&"ui_accept",true)
			action(&"ui_accept",false)
		else:
			var point: Vector2 = button.get_viewport_transform()*button.get_global_rect().get_center()
			for pressed in [true,false]:
				var event := InputEventMouseButton.new()
				event.position = point
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = pressed
				Input.parse_input_event(event)
				Input.flush_buffered_events()
		check(menu.get_node("MenuNavigation").transitioning, "GUI activation schedules navigation")
		menu.get_node("MenuNavigation").navigate(&"free_flight") # Duplicate activation.
		await scene_changed
		await process_frame
		check(not is_instance_valid(menu),"Old menu freed")
		var flight := current_scene as PlayableFlightSession
		check(flight!=null,"Real activation launches playable scene")
		if flight==null:
			quit(1)
			return
		check(count_bodies(root)==1,"Exactly one drone body")
		check(not flight.body.armed and flight.keyboard.throttle==0 and flight.body.rotor_speeds==Vector4.ZERO,"Fresh disarmed motor state")
		check(flight.control.supervisor.controller.integral_nm==Vector3.ZERO,"Fresh PID state")
		key(KEY_SPACE)
		await create_timer(0.05).timeout
		check(flight.body.armed,"Arm after scene entry")
		flight.keyboard.key_event(KEY_W,true)
		await create_timer(0.8).timeout
		check(flight.keyboard.throttle>0 and flight.body.rotor_speeds.length()>0,"Flight develops motor state")
		key(KEY_ESCAPE)
		check(flight.paused and not flight.body.armed,"Escape pause disarms")
		key(KEY_ESCAPE)
		check(not flight.paused and not flight.body.armed,"Escape resume stays disarmed")
		key(KEY_R)
		await create_timer(0.05).timeout
		check(flight.keyboard.throttle==0 and not flight.body.armed,"Restart after navigation remains safe")
		key(KEY_SPACE)
		await create_timer(0.05).timeout
		flight.keyboard.key_event(KEY_W,false)
		flight.keyboard.key_event(KEY_W,true)
		await create_timer(0.8).timeout
		check(flight.body.armed,"Exit scenario starts armed")
		if mode=="mouse":
			# Also test the public teardown while still armed/moving.
			flight.return_to_menu()
		else:
			key(KEY_ESCAPE)
			var back: Button = flight.pause_panel.get_child(2)
			check(back.text=="Return to Main Menu","Pause has clearly named return option")
			back.grab_focus()
			action(&"ui_accept",true)
			action(&"ui_accept",false)
		check(not flight.body.armed and flight.body.applied_thrusts_n==Vector4.ZERO and flight.body.rotor_speeds==Vector4.ZERO,"Teardown clears forces and motor state immediately")
		check(flight.keyboard.throttle==0 and flight.control.supervisor.controller.integral_nm==Vector3.ZERO,"Teardown clears throttle and PID")
		flight.return_to_menu() # Duplicate request is harmless.
		await scene_changed
		await process_frame
		check(not is_instance_valid(flight),"Flight freed after return")
		check(not paused and count_bodies(root)==0,"Menu unpaused with no leftover drone")
		check(current_scene.scene_file_path=="res://scenes/main_menu.tscn","Returned to real menu")
	print("%s: menu flight lifecycle (%d checks, %d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures])
	quit(0 if failures==0 else 1)
