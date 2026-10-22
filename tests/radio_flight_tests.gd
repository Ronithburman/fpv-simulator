extends SceneTree
var checks := 0
var failures := 0
var raw := {0:0.0,1:0.0,2:-1.0,3:0.0}
var devices := {42:{"name":"SIMULATED Boxer","guid":"same"},43:{"name":"SIMULATED Boxer","guid":"same"}}
var stale := false
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	call_deferred("run")
func profile() -> Dictionary:
	var channels := {}
	var mapping := {"throttle":2,"yaw":3,"roll":0,"pitch":1}
	for channel in mapping:
		channels[channel] = {"axis":mapping[channel],"min":-1.0,"max":1.0,"center":0.0,"reverse":channel=="pitch","deadzone":0.0}
	return {"version":1,"name":"SIMULATED Boxer calibration","device_hint":{"name":"SIMULATED Boxer","guid":"same"},"channels":channels}
func poll(tick: int) -> Dictionary:
	return {"devices":devices,"raw":raw,"tick":tick-1 if stale else tick}
func key(s: PlayableFlightSession, code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	s._input(event)
func steps(count: int = 4) -> void:
	for i in count:
		await physics_frame
func safe(s: PlayableFlightSession, label: String) -> void:
	check(not s.body.armed and s.body.demand_n==Vector4.ZERO and s.body.applied_thrusts_n==Vector4.ZERO,label+" force gate")
	check(s.control.supervisor.controller.integral_nm==Vector3.ZERO,label+" PID clear")
func run() -> void:
	var p := profile()
	var radio := RadioFlightInput.new()
	check(radio.select(42,p,devices),"Explicit selection with similar identities")
	var result := radio.sample(poll(1),1)
	check(result.valid and result.throttle==0 and result.sticks==Vector3.ZERO,"Centered sticks and noncentering throttle minimum")
	raw = {0:2.0,1:-2.0,2:2.0,3:2.0}
	result = radio.sample(poll(2),2)
	check(result.valid and result.throttle==1 and result.sticks==Vector3.ONE,"Saved axis mapping, reversal and clamping")
	check(FlightConventions.pilot_rates_to_body(result.sticks.x,result.sticks.y,result.sticks.z)==Vector3(-1,-1,-1),"Pilot to body signs")
	check(not radio.sample(poll(2),2).valid,"Reused sample rejected")
	check(not radio.sample(poll(2),3).valid,"Old snapshot rejected")
	for invalid in [{},{0:NAN,1:0.0,2:-1.0,3:0.0}]:
		raw = invalid
		check(not radio.sample(poll(4+checks),4+checks).valid,"Missing/nonfinite input unavailable")
	for invalid in [{},{"version":99}]:
		check(not radio.select(42,invalid,devices),"Incomplete/corrupt profile rejected")
	check(not radio.select(99,p,devices),"Missing device rejected")
	var mismatched := p.duplicate(true)
	mismatched.device_hint.guid = "different"
	check(not radio.select(42,mismatched,devices),"Known incompatible GUID rejected")
	var s := load("res://scenes/flight/playable_flight_session.tscn").instantiate() as PlayableFlightSession
	root.add_child(s)
	s.radio_sample_provider = poll
	await steps()
	check(s.input_source=="Keyboard","Keyboard is default")
	s.keyboard.key_event(KEY_W,true)
	await steps(12)
	check(s.keyboard.throttle>0,"Keyboard remains operational")
	check(not s.select_radio(42,{},devices),"Session rejects invalid calibration")
	key(s,KEY_SPACE)
	await steps()
	safe(s,"Invalid calibration cannot arm")
	check(s.select_radio(42,p,devices),"Select radio disarmed")
	check(s.keyboard.throttle==0 and s.keyboard.held.is_empty(),"Source change clears keyboard")
	raw = {0:0.0,1:0.0,2:0.0,3:0.0}
	key(s,KEY_SPACE)
	await steps()
	safe(s,"High throttle arm rejected")
	check(s.control.throttle==0.5,"Direct analog throttle")
	raw[2] = -1.0
	await steps()
	safe(s,"No delayed arm when lowering throttle")
	key(s,KEY_SPACE)
	await steps()
	check(s.body.armed,"Explicit low-throttle radio arm")
	check(not s.select_keyboard() and not s.select_radio(43,p,devices),"Reject source/device changes armed")
	key(s,KEY_W)
	await steps()
	check(s.control.throttle==0 and s.keyboard.throttle==0,"Keyboard flight commands ignored in radio mode")
	# Each pilot direction reaches existing rate conversion, without added ramps.
	for channel in ["roll","pitch","yaw"]:
		for direction in [-1.0,1.0]:
			raw = {0:0.0,1:0.0,2:-1.0,3:0.0}
			var axis: int = p.channels[channel].axis
			raw[axis] = -direction if channel=="pitch" else direction
			await steps(2)
			var expected := Vector3.ZERO
			expected[["roll","pitch","yaw"].find(channel)] = direction
			check(s.control.sticks==expected,"Immediate analog "+channel+str(direction))
			var target: Vector3 = s.control.supervisor.telemetry.pid.target
			check(target.dot(FlightConventions.pilot_rates_to_body(expected.x,expected.y,expected.z))>0,"Rate target sign "+channel+str(direction))
	raw = {0:0.0,1:0.0,2:0.0,3:0.0}
	await steps(15)
	check(s.body.rotor_speeds.length()>0,"Live radio develops motor state")
	s._radio_connection(42,false)
	safe(s,"Disconnect immediate")
	check(s.input_source=="Radio" and s.radio.devices.selected_id==-1 and not s.radio.command.valid,"Disconnect no fallback")
	s._radio_connection(42,true)
	key(s,KEY_SPACE)
	await steps()
	safe(s,"Reconnect cannot arm without selection")
	check(s.select_radio(43,p,devices),"Explicit changed runtime ID selection")
	raw[2] = -1.0
	key(s,KEY_SPACE)
	await steps()
	check(s.body.armed,"Reselected manual arm")
	raw[0] = NAN
	await steps()
	safe(s,"Nonfinite sample")
	raw[0] = 0.0
	await steps()
	safe(s,"Valid input restoration never rearms")
	key(s,KEY_SPACE)
	await steps()
	stale = true
	await steps()
	safe(s,"Stale provider")
	stale = false
	key(s,KEY_SPACE)
	await steps()
	s.set_paused(true)
	safe(s,"Pause immediate")
	check(not s.radio.command.valid,"Pause clears live sample")
	s.set_paused(false)
	await steps()
	safe(s,"Resume")
	s.set_paused(true)
	s.set_paused(false)
	key(s,KEY_SPACE)
	await steps()
	check(s.body.armed,"Immediate manual arm after resume consumes prior disarm safely")
	s.focus_changed(false)
	safe(s,"Focus loss")
	s.focus_changed(true)
	s.set_paused(false)
	await steps()
	safe(s,"Focus return")
	key(s,KEY_SPACE)
	await steps()
	s.restart()
	await steps()
	safe(s,"Restart")
	check(s.body.rotor_speeds==Vector4.ZERO,"Restart clears rotor state")
	if DisplayServer.get_name()!="headless":
		s.set_paused(true)
		for size in [Vector2i(1280,720),Vector2i(1920,1080)]:
			DisplayServer.window_set_size(size)
			root.size = size
			await process_frame
			await RenderingServer.frame_post_draw
			check(s.pause_shell.get_global_rect().end.y<=root.get_visible_rect().size.y,"Pause UI within viewport")
			check(s.input_selector.get_global_rect().end.y<=s.pause_shell.get_global_rect().end.y,"Selector actions fit pause panel")
			check(root.get_texture().get_image().save_png("res://generated/automation/stage7c-%dx%d.png" % [size.x,size.y])==OK,"Capture")
		s.set_paused(false)
	key(s,KEY_SPACE)
	await steps()
	s.return_to_menu()
	safe(s,"Radio armed teardown")
	check(s.body.rotor_speeds==Vector4.ZERO,"Teardown rotor clear")
	await scene_changed
	s.queue_free() # This test attached its first session directly rather than current_scene.
	await process_frame
	change_scene_to_file("res://scenes/flight/playable_flight_session.tscn")
	await scene_changed
	var fresh := current_scene as PlayableFlightSession
	await steps()
	check(fresh.input_source=="Keyboard" and fresh.radio.devices.selected_id==-1,"Reentry fresh default input")
	safe(fresh,"Reentry")
	fresh.queue_free()
	await process_frame
	print("%s: radio flight integration (%d checks, %d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures])
	quit(0 if failures==0 else 1)

