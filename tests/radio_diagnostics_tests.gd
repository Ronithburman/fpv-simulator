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
func run() -> void:
	var s := RadioDiagnosticState.new()
	check(s.devices.is_empty() and s.selected_id==-1,"No controller")
	check(not s.select_device(99) and s.axes.is_empty(),"Missing selection")
	s.connection_changed(2,true,{"name":"SIMULATED Pocket","guid":"shared-type"})
	check(s.devices.size()==1 and s.selected_id==-1,"One connection does not auto-select")
	s.connection_changed(7,true,{"name":"SIMULATED Boxer","guid":"shared-type"})
	check(s.devices.size()==2,"Multiple controllers")
	check(s.select_device(2),"Explicit selection")
	var axis := InputEventJoypadMotion.new()
	axis.device = 2
	axis.axis = 1
	axis.axis_value = -0.75
	s.input_event(axis)
	check(s.axes.get(1)==-0.75,"Axis event updates selected device")
	axis.device = 7
	axis.axis_value = 0.9
	s.input_event(axis)
	check(s.axes[1]==-0.75,"Other device cannot update selection")
	var button := InputEventJoypadButton.new()
	button.device = 2
	button.button_index = 3
	button.pressed = true
	s.input_event(button)
	check(s.buttons.get(3)==true,"Button press")
	button.pressed = false
	s.input_event(button)
	check(s.buttons[3]==false,"Button release")
	s.select_device(7)
	check(s.axes.is_empty() and s.buttons.is_empty(),"Switching devices clears prior samples")
	s.select_device(2)
	s.connection_changed(7,false)
	check(s.selected_id==2,"Unselected disconnect preserves selection")
	s.connection_changed(2,false)
	check(s.selected_id==-1 and s.axes.is_empty() and s.buttons.is_empty(),"Selected disconnect clears live data")
	s.connection_changed(8,true,{"name":"SIMULATED Pocket","guid":"shared-type"})
	check(s.selected_id==-1,"Changed runtime ID does not auto-select")
	s.input_event(button)
	check(s.buttons.is_empty(),"Old ID events ignored")
	s.select_device(8)
	s.axis_update(8,0,0.5)
	s.connection_changed(8,true,{"name":"SIMULATED different device"})
	check(s.selected_id==-1 and s.axes.is_empty(),"Reused ID invalidates selection")
	s.select_device(8)
	s.axis_update(8,-1,1)
	s.axis_update(8,0,NAN)
	s.button_update(8,JOY_BUTTON_MAX,true)
	check(s.axes.is_empty() and s.buttons.is_empty(),"Invalid inputs ignored")
	s.replace_devices({})
	check(s.selected_id==-1,"Missing from snapshot invalidates selection")
	for index in 100:
		s.log_event(str(index))
	check(s.events.size()==64,"Log bounded")
	s.connection_changed(10,true,{})
	s.select_device(10)
	s.axis_update(10,0,0.4)
	check(not s.select_device(123) and s.axes.is_empty(),"Invalid selection clears active samples")
	var view = load("res://scenes/diagnostics/radio_diagnostics.tscn").instantiate()
	root.add_child(view)
	await process_frame
	check(view.state.selected_id==-1,"Real scene starts without selection regardless of attached hardware")
	check(view.values.text.contains("unavailable"),"Real scene clearly clears live display")
	print("OBSERVED GODOT DEVICES (not hardware verification): "+str(Input.get_connected_joypads()))
	view.queue_free()
	await process_frame
	print("%s: Stage 7A simulated diagnostics (%d checks, %d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures])
	quit(0 if failures==0 else 1)
