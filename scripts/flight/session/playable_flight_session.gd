class_name PlayableFlightSession
extends Node3D
var keyboard := KeyboardFlightInput.new()
var body: DroneRigidBody
var control: DroneControlAdapter
var cameras: FlightCameras
var paused := false
var leaving := false
var focused := true
var hud: Label
var pause_panel: VBoxContainer
const SPAWN := Transform3D(Basis.IDENTITY, Vector3(0,0.03,0))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	body = preload("res://scenes/flight/drone_test_body.tscn").instantiate()
	body.transform = SPAWN
	body.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(body)
	control = DroneControlAdapter.new()
	control.body = body
	add_child(control)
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
	pause_panel = VBoxContainer.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(32,250)
	layer.add_child(pause_panel)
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
	pause_panel.hide()

func clear_commands() -> void:
	keyboard.clear()
	control.request_disarm()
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
	keyboard.key_event(key,true)
	match key:
		KEY_SPACE:
			if body.armed:
				clear_commands()
			else:
				# Keyboard safety policy is stricter than Stage 3's 5% threshold.
				if keyboard.throttle <= 0.000001:
					control.request_arm()
		KEY_R: restart()
		KEY_C: cameras.toggle()
		KEY_BRACKETLEFT: cameras.adjust_tilt(-2.5)
		KEY_BRACKETRIGHT: cameras.adjust_tilt(2.5)

func _physics_process(dt: float) -> void:
	if not leaving and not paused and focused:
		keyboard.advance(dt)
		control.sticks = keyboard.sticks
		control.throttle = keyboard.throttle

func _process(_dt: float) -> void:
	if hud == null:
		return
	var rates := body.global_basis.transposed()*body.angular_velocity
	hud.text = "THRUSTARC  /  ENGINEERING FLIGHT\n%s  |  ACRO  |  THROTTLE %.0f%%\nHeight above ground (COM) %.2f m  |  Speed %.2f m/s\nBody XYZ rates %s rad/s  |  Tilt %.1f°\n\nW/S throttle  •  Arrows pitch/roll  •  A/D yaw\nSpace arm/disarm  •  R restart  •  C camera\n[ / ] tilt  •  Esc pause / close session\nKeyboard test input; analog radio validation pending%s" % ["ARMED" if body.armed else "DISARMED",keyboard.throttle*100,body.global_position.y,body.linear_velocity.length(),str(rates),cameras.tilt_degrees,"\nPAUSED — resume remains disarmed" if paused else ""]
