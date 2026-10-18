extends SceneTree
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func key(session: PlayableFlightSession, code: int, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	session._input(event)
func run() -> void:
	var input := KeyboardFlightInput.new()
	for pair in [[KEY_RIGHT,0,1],[KEY_LEFT,0,-1],[KEY_UP,1,1],[KEY_DOWN,1,-1],[KEY_D,2,1],[KEY_A,2,-1]]:
		input = KeyboardFlightInput.new()
		input.key_event(pair[0],true)
		input.advance(1)
		check(input.sticks[pair[1]]*pair[2] > 0.9,"Keyboard direction")
	input = KeyboardFlightInput.new()
	input.key_event(KEY_W,true)
	input.advance(1)
	check(absf(input.throttle-0.3)<1e-6,"Throttle time based")
	input.clear()
	input.key_event(KEY_W,true)
	input.advance(1)
	check(input.throttle==0,"Held key blocked until release")
	input.key_event(KEY_W,false)
	input.key_event(KEY_W,true)
	input.advance(10)
	check(input.throttle==1,"Throttle bounded")
	var session := load("res://scenes/flight/playable_flight_session.tscn").instantiate() as PlayableFlightSession
	root.add_child(session)
	await physics_frame
	await physics_frame
	key(session,KEY_W)
	await create_timer(0.1).timeout
	key(session,KEY_W,false)
	key(session,KEY_SPACE)
	await physics_frame
	await physics_frame
	check(not session.body.armed,"Nonzero throttle rejects keyboard arm")
	session.restart()
	await physics_frame
	await physics_frame
	check(not session.body.armed and session.keyboard.throttle==0,"Reset disarms and clears throttle")
	key(session,KEY_SPACE)
	await create_timer(0.05).timeout
	check(session.body.armed,"Explicit zero throttle arm")
	key(session,KEY_W)
	await create_timer(0.8).timeout
	key(session,KEY_W,false)
	check(session.body.global_position.is_finite(),"Finite running flight")
	var pose := session.body.transform
	var velocity := session.body.linear_velocity
	key(session,KEY_C)
	check(session.body.transform==pose and session.body.linear_velocity==velocity,"Camera toggle preserves body state")
	key(session,KEY_ESCAPE)
	check(session.paused and not session.body.armed and session.body.demand_n==Vector4.ZERO,"Pause clears commands and disarms")
	await process_frame
	pose = session.body.transform
	for frame in 4:
		await process_frame
	check(session.body.transform==pose,"Pause freezes physics")
	key(session,KEY_ESCAPE)
	await physics_frame
	check(not session.body.armed and session.keyboard.throttle==0,"Resume stays disarmed")
	session.focus_changed(false)
	session.focus_changed(true)
	session.set_paused(false)
	await physics_frame
	check(not session.body.armed and session.keyboard.sticks==Vector3.ZERO,"Focus return stays disarmed")
	session.cameras.adjust_tilt(100)
	check(session.cameras.tilt_degrees==45,"Tilt upper bound")
	session.cameras.adjust_tilt(-100)
	check(session.cameras.tilt_degrees==0,"Tilt lower bound")
	# Optional rendered viewport capture, never attempted headlessly.
	if DisplayServer.get_name() != "headless":
		for size in [Vector2i(1280,720),Vector2i(1920,1080)]:
			DisplayServer.window_set_size(size)
			root.size = size
			await process_frame
			await RenderingServer.frame_post_draw
			var error := root.get_texture().get_image().save_png("res://generated/automation/stage4-%dx%d.png" % [size.x,size.y])
			check(error==OK,"Screenshot saved")
	session.queue_free()
	await process_frame
	print("%s: flight session smoke (%d checks, %d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures])
	quit(0 if failures==0 else 1)
