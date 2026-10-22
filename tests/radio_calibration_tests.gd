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
	var cal := RadioCalibration.new()
	var raw := {0:0.0,1:0.0,2:-1.0,3:0.0}
	var mapping := {"throttle":2,"yaw":3,"roll":0,"pitch":1} # Simulated Boxer reference only.
	for channel in RadioProfile.CHANNELS:
		cal.begin(channel,raw)
		var axis: int = mapping[channel]
		var moved := raw.duplicate()
		moved[axis] = 1.0
		cal.sample(moved)
		check(cal.candidate==axis,"Candidate follows moved axis")
		check(cal.confirm(),"Assignment requires confirmation")
		moved[axis] = -0.8 if channel!="throttle" else -1.0
		cal.sample(moved)
		moved[axis] = 1.0
		cal.sample(moved)
		if channel!="throttle":
			moved[axis] = 0.1
			check(cal.capture_center(moved),"Capture asymmetric center")
		check(cal.finish(false,0.02),"Endpoints and center finish")
	var p := cal.profile("SIMULATED Boxer",{"name":"same name","guid":"same type"})
	check(RadioProfile.errors(p).is_empty(),"Complete schema valid")
	var out := RadioProfile.normalize(p,{0:0.1,1:0.1,2:-1.0,3:0.1},true)
	check(out.valid and out.values.throttle==0 and out.values.roll==0,"Low noncentering throttle and centered roll")
	out = RadioProfile.normalize(p,{0:1.0,1:-0.8,2:1.0,3:0.1},true)
	check(out.values.throttle==1 and out.values.roll==1 and out.values.pitch==-1,"Full ranges normalized")
	out = RadioProfile.normalize(p,{0:0.55,1:0.1,2:0,3:0.1},true)
	check(absf(out.values.roll-((0.5-0.02)/0.98))<1e-6 and out.values.throttle==0.5,"Independent positive center range")
	out = RadioProfile.normalize(p,{0:-0.35,1:0.1,2:0,3:0.1},true)
	check(absf(out.values.roll+((0.5-0.02)/0.98))<1e-6,"Independent negative range")
	out = RadioProfile.normalize(p,{0:0.11,1:0.1,2:-0.98,3:0.1},true)
	check(out.values.roll==0 and out.values.throttle>0,"Centered deadzone, no throttle deadzone")
	for channel in RadioProfile.CHANNELS:
		var r := p.duplicate(true)
		r.channels[channel].reverse = true
		var value := RadioProfile.normalize(r,{0:1,1:1,2:1,3:1},true)
		check(value.values[channel]==(0 if channel=="throttle" else -1),"Channel reversal")
	check(not RadioProfile.normalize(p,raw,false).valid,"Disconnected is invalid rather than zero")
	check(not RadioProfile.normalize(p,{0:NAN},true).valid,"Nonfinite raw rejected")
	check(not RadioProfile.normalize(p,{},true).valid,"Missing samples rejected")
	for corrupt in ["range","center","duplicate","nan","version","missing"]:
		var r := p.duplicate(true)
		match corrupt:
			"range": r.channels.roll.max = r.channels.roll.min
			"center": r.channels.roll.center = r.channels.roll.max
			"duplicate": r.channels.roll.axis = r.channels.yaw.axis
			"nan": r.channels.throttle.min = NAN
			"version": r.version = 99
			"missing": r.channels.erase("pitch")
		check(not RadioProfile.errors(r).is_empty(),"Reject invalid "+corrupt)
	cal.begin("pitch",raw)
	cal.sample({0:1.0,1:0,2:-1,3:0})
	check(not cal.confirm(),"Duplicate-axis assignment rejected")
	var source := RadioDiagnosticState.new()
	source.connection_changed(1,true,{"name":"same","guid":"same"})
	source.connection_changed(2,true,{"name":"same","guid":"same"})
	check(source.selected_id==-1,"Ambiguous identities do not select")
	source.select_device(1)
	source.connection_changed(1,false)
	source.connection_changed(9,true,{"name":"same","guid":"same"})
	check(source.selected_id==-1 and not RadioProfile.normalize(p,raw,source.selected_id>=0).valid,"Reconnect needs explicit selection")
	var directory := "res://generated/automation/profile-test-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var path := RadioProfileStore.save(p,directory)
	check(not path.is_empty(),"Safe profile save")
	check(RadioProfileStore.load_profile(path)==p,"Profile round trip")
	var second := RadioProfileStore.save(p,directory)
	check(second!=path and RadioProfileStore.load_profile(path)==p,"New revision preserves old save")
	var bad_path := directory.path_join("corrupt.json")
	var f := FileAccess.open(bad_path,FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	check(RadioProfileStore.load_profile(bad_path).is_empty(),"Corrupted JSON rejected")
	check(RadioProfileStore.save({},directory).is_empty(),"Incomplete profile not saved")
	var scene = load("res://scenes/diagnostics/radio_calibration.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.state.selected_id==-1 and scene.preview.text.contains("INVALID"),"Calibration scene starts invalid/unselected")
	scene.state.connection_changed(42,true,{"name":"SIMULATED"})
	scene.state.select_device(42)
	scene.state.axes = raw.duplicate()
	scene.calibration.channels = p.channels.duplicate(true)
	scene.profile_name.text = "SIMULATED UI"
	scene._draw_text()
	check(not scene.preview.text.contains("INVALID"),"Completed selected draft produces preview")
	scene._connection(42,false)
	check(scene.state.selected_id==-1 and scene.calibration.channels.is_empty() and scene.preview.text.contains("INVALID"),"UI disconnect clears draft and preview")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		for size in [Vector2i(1280,720),Vector2i(1920,1080)]:
			DisplayServer.window_set_size(size)
			root.size = size
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://generated/automation/calibration-%dx%d.png" % [size.x,size.y])
	scene.queue_free()
	await process_frame
	print("%s: Stage 7B simulated calibration (%d checks, %d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures])
	quit(0 if failures==0 else 1)
