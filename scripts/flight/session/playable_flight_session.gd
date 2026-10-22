class_name PlayableFlightSession
extends Node3D
var keyboard := KeyboardFlightInput.new()
var radio := RadioFlightInput.new()
var input_source := "Keyboard"
var radio_arm_pending := false
var radio_sample_provider: Callable # Synchronous test seam; production polls Godot.
var input_selector: FlightInputSelector
var body: DroneRigidBody
var control: DroneControlAdapter
var cameras: FlightCameras
var paused := false
var leaving := false
var focused := true
var hud: Label
var pause_panel: VBoxContainer
var pause_shell: PanelContainer
const SPAWN := Transform3D(Basis.IDENTITY, Vector3(0,0.03,0))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	body = preload("res://scenes/flight/drone_test_body.tscn").instantiate()
	body.transform = SPAWN
	body.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(body)
	control = DroneControlAdapter.new()
	control.body = body
	body.sampled.connect(_sample_radio)
	add_child(control)
	Input.joy_connection_changed.connect(_radio_connection)
	cameras = FlightCameras.new()
	add_child(cameras)
	cameras.setup(body)
	_build_hud()

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(margin)
	hud = Label.new()
	hud.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud.add_theme_font_size_override("font_size",20)
	hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x",2)
	hud.add_theme_constant_override("shadow_offset_y",2)
	hud.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	margin.add_child(hud)
	pause_shell = PanelContainer.new()
	layer.add_child(pause_shell)
	pause_shell.anchor_left = 0.55
	pause_shell.anchor_top = 0.06
	pause_shell.anchor_right = 0.98
	pause_shell.anchor_bottom = 0.94
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color("22262a")
	for side in ["left","right","top","bottom"]:
		backdrop.set_content_margin(SIDE_LEFT if side=="left" else SIDE_RIGHT if side=="right" else SIDE_TOP if side=="top" else SIDE_BOTTOM,16)
	pause_shell.add_theme_stylebox_override("panel",backdrop)
	var scroll := ScrollContainer.new()
	pause_shell.add_child(scroll)
	pause_panel = VBoxContainer.new()
	pause_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pause_panel)
	for caption in ["Resume flight", "Restart disarmed", "Return to Main Menu", "Close test session"]:
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size = Vector2(240,48)
		pause_panel.add_child(button)
		if caption == "Resume flight":
			button.pressed.connect(func(): set_paused(false))
		elif caption == "Restart disarmed":
			button.pressed.connect(restart)
		elif caption == "Return to Main Menu":
			button.pressed.connect(return_to_menu)
		else:
			button.pressed.connect(func(): _prepare_exit(); get_tree().quit())
	input_selector = FlightInputSelector.new()
	input_selector.session = self
	pause_panel.add_child(input_selector)
	pause_panel.hide()
	pause_shell.hide()

func clear_commands() -> void:
	keyboard.clear()
	radio_arm_pending = false
	radio.command = {"valid": false}
	control.request_disarm()
	if input_source == "Radio":
		control.set_available(false)
	control.sticks = Vector3.ZERO
	control.throttle = 0

func _prepare_exit() -> void:
	leaving = true
	clear_commands()
	control.set_available(false)
	body.freeze = true
	body.rotor_speeds = Vector4.ZERO
	keyboard.blocked.clear()
	get_tree().paused = false

func return_to_menu() -> void:
	if leaving:
		return
	_prepare_exit()
	_finish_return.call_deferred()

func _finish_return() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	if error != OK:
		leaving = false
		body.freeze = false
		control.set_available(focused)
		set_paused(true)
		push_error("Unable to return to menu: %s" % error)

func restart() -> void:
	clear_commands()
	control.reset_test(SPAWN)
	cameras.reset_follow()
	set_paused(false)

func set_paused(value: bool) -> void:
	clear_commands()
	paused = value
	get_tree().paused = value
	pause_panel.visible = value
	pause_shell.visible = value
	if value:
		pause_panel.get_child(0).grab_focus()

func focus_changed(value: bool) -> void:
	focused = value
	clear_commands()
	control.set_available(value)
	if not value:
		set_paused(true)

func _notification(what: int) -> void:
	if control == null or leaving:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focus_changed(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focus_changed(true)

func _input(event: InputEvent) -> void:
	if leaving:
		return
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		return
	if event is not InputEventKey:
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if not event.pressed:
		keyboard.key_event(key,false)
		return
	if event.echo or not focused:
		return
	if key == KEY_ESCAPE:
		set_paused(not paused)
		get_viewport().set_input_as_handled()
		return
	if paused:
		return
	if input_source == "Keyboard":
		keyboard.key_event(key,true)
	match key:
		KEY_SPACE:
			if body.armed:
				clear_commands()
			elif input_source == "Radio":
				radio_arm_pending = true
			else:
				# Keyboard safety policy is stricter than Stage 3's 5% threshold.
				if keyboard.throttle <= 0.000001:
					control.request_arm()
		KEY_R: restart()
		KEY_C: cameras.toggle()
		KEY_BRACKETLEFT: cameras.adjust_tilt(-2.5)
		KEY_BRACKETRIGHT: cameras.adjust_tilt(2.5)

func _physics_process(dt: float) -> void:
	if not leaving and not paused and focused and input_source == "Keyboard":
		control.set_available(true)
		keyboard.advance(dt)
		control.sticks = keyboard.sticks
		control.throttle = keyboard.throttle

func _process(_dt: float) -> void:
	if hud == null:
		return
	var rates := body.global_basis.transposed()*body.angular_velocity
	var help := "W/S throttle | Arrows pitch/roll | A/D yaw" if input_source=="Keyboard" else "Radio sticks: calibrated throttle / roll / pitch / yaw"
	hud.text = "THRUSTARC / ENGINEERING FLIGHT\n%s | ACRO | THROTTLE %.0f%%\nHeight above ground (COM) %.2f m | Speed %.2f m/s\nBody XYZ rates %s rad/s | Tilt %.1f degrees\n\n%s\nSpace arm/disarm | R restart | C camera\n[ / ] tilt | Esc pause / close session\n%s%s" % ["ARMED" if body.armed else "DISARMED",control.throttle*100,body.global_position.y,body.linear_velocity.length(),str(rates),cameras.tilt_degrees,help,input_status(),"\nPAUSED - resume remains disarmed" if paused else ""]

func input_status() -> String:
	if input_source == "Keyboard":
		return "Input: Keyboard"
	return "Input: Radio | %s | Profile: %s\n%s | Calibrated throttle: %s" % [radio.device_name,radio.profile.get("name","none"),radio.status,"%.1f%%" % (radio.command.throttle*100) if radio.command.get("valid",false) else "unavailable"]

func select_keyboard() -> bool:
	if body.armed or leaving:
		return false
	clear_commands()
	radio.clear_selection()
	input_source = "Keyboard"
	return true

func select_radio(id: int, profile: Dictionary, devices: Dictionary) -> bool:
	if body.armed or leaving:
		return false
	clear_commands()
	input_source = "Radio"
	control.set_available(false)
	return radio.select(id,profile,devices)

func _radio_connection(id: int, connected: bool) -> void:
	if radio.connection_changed(id,connected) and input_source == "Radio":
		clear_commands()
		control.set_available(false)

func _sample_radio() -> void:
	if input_source != "Radio":
		return
	if leaving or paused or not focused:
		clear_commands()
		control.set_available(false)
		return
	var snapshot: Dictionary = radio_sample_provider.call(body.ticks) if radio_sample_provider.is_valid() else radio.poll(body.ticks)
	var command := radio.sample(snapshot,body.ticks)
	if not command.valid:
		clear_commands()
		control.set_available(false)
		return
	var was_available := control.available
	control.set_available(true)
	control.throttle = command.throttle
	control.sticks = command.sticks
	# 0.5% calibrated travel tolerance, stricter than the existing supervisor.
	if command.throttle > 0.005:
		radio_arm_pending = false
	elif radio_arm_pending and was_available:
		# Let the existing adapter consume the selection's disarm request first.
		control.request_arm()
		radio_arm_pending = false
