extends Control
var state := RadioDiagnosticState.new()
var picker: OptionButton
var identity: Label
var values: Label
var history: Label
var elapsed := 0.0

func metadata(id: int) -> Dictionary:
	return {"name":Input.get_joy_name(id),"guid":Input.get_joy_guid(id),"known_mapping":Input.is_joy_known(id),"platform_info":Input.get_joy_info(id)}

func _ready() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_"+side,24)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",12)
	scroll.add_child(column)
	add_label(column,"THRUSTARC — RADIO INPUT DIAGNOSTICS",24)
	add_label(column,"RAW GODOT INPUT — NOT CALIBRATED — NO FLIGHT OR ARMING CONNECTION",18)
	add_label(column,"Select a device manually. Reconnect requires selection again.\nGUID/name/USB IDs describe a device type; runtime IDs can change or be reused.\nSerial numbers may be unavailable. No guaranteed stable physical identity.",16)
	picker = OptionButton.new()
	picker.custom_minimum_size.y = 44
	column.add_child(picker)
	picker.item_selected.connect(_selected)
	identity = add_label(column,"",16)
	values = add_label(column,"",18)
	history = add_label(column,"",16)
	var close := Button.new()
	close.text = "Close diagnostics"
	column.add_child(close)
	close.pressed.connect(func(): get_tree().quit())
	Input.joy_connection_changed.connect(_connection)
	_refresh()
	picker.grab_focus()
	_draw_text()

func add_label(parent: Node, text_value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",font_size)
	parent.add_child(label)
	return label

func _refresh() -> void:
	var snapshot := {}
	for id in Input.get_connected_joypads():
		snapshot[id] = metadata(id)
	state.replace_devices(snapshot)
	picker.clear()
	picker.add_item("No device selected — %d connected" % state.devices.size(),-1)
	var index := 0
	for id in state.devices:
		picker.add_item("%s  [runtime ID %d]" % [state.devices[id].name,id],id)
		if id == state.selected_id:
			index = picker.item_count-1
	picker.select(index)

func _connection(id: int, connected: bool) -> void:
	var info: Dictionary = metadata(id) if connected else state.devices.get(id,{})
	state.connection_changed(id,connected,info)
	_refresh()
	_draw_text()

func _selected(index: int) -> void:
	state.select_device(picker.get_item_id(index) if index>0 else -1)
	_poll()
	_draw_text()

func _poll() -> void:
	var id := state.selected_id
	if id < 0:
		return
	if id not in Input.get_connected_joypads():
		_connection(id,false)
		return
	for axis in JOY_AXIS_MAX:
		state.axis_update(id,axis,Input.get_joy_axis(id,axis))
	for button in JOY_BUTTON_MAX:
		state.button_update(id,button,Input.is_joy_button_pressed(id,button))

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		state.input_event(event)
		# Radio sticks/buttons must not navigate or activate diagnostic GUI controls.
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed >= 0.1:
		elapsed = 0
		_poll()
		_draw_text()

func _draw_text() -> void:
	if not state.devices.has(state.selected_id):
		identity.text = "No active device. Live input cleared."
		values.text = "Axes: unavailable\nButtons: unavailable"
	else:
		identity.text = "Runtime ID %d\n%s" % [state.selected_id,JSON.stringify(state.devices[state.selected_id],"  ")]
		var rows: Array[String] = ["Godot axis slots (not a detected hardware axis count):"]
		for axis in JOY_AXIS_MAX:
			rows.append("Axis %d: %+.5f" % [axis,state.axes.get(axis,0.0)])
		var pressed: Array[String] = []
		for index in state.buttons:
			if state.buttons[index]:
				pressed.append(str(index))
		rows.append("Pressed button indices: %s" % (", ".join(pressed) if not pressed.is_empty() else "none"))
		rows.append("Polled slots: %d axes / %d buttons. Zero does not prove a channel exists.\nValues may be normalized/remapped by Godot or Windows; these are not raw USB HID bytes." % [JOY_AXIS_MAX,JOY_BUTTON_MAX])
		values.text = "\n".join(rows)
	history.text = "Connection / button events (latest 12, retained max 64):\n" + "\n".join(state.events.slice(maxi(0,state.events.size()-12)))
