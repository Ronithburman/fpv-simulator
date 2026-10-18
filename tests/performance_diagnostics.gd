extends SceneTree
## Diagnostic-only runner. No production scene/script changes.
var failures: Array[String] = []
var frame_ms: Array[float] = []
var physics_ms: Array[float] = []
var collecting := false
var last_usec := 0
var transitions: Array = []
var counts: Array = []
var report: Dictionary = {}
var seconds := 3.0
var cycles := 5
var size := Vector2i(1280,720)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = clampf(arg.get_slice("=",1).to_float(),3,30)
		if arg.begins_with("--cycles="):
			cycles = clampi(arg.get_slice("=",1).to_int(),2,12)
		if arg == "--1080":
			size = Vector2i(1920,1080)
	process_frame.connect(sample_frame)
	call_deferred("run")

func sample_frame() -> void:
	var now := Time.get_ticks_usec()
	if collecting and last_usec > 0:
		frame_ms.append((now-last_usec)/1000.0)
		physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000)
	last_usec = now

func check(ok: bool, label: String) -> void:
	if not ok and label not in failures:
		failures.append(label)

func population(node: Node) -> Dictionary:
	var result := {"nodes":1,"rigid_bodies":int(node is RigidBody3D)}
	for child in node.get_children():
		var sub := population(child)
		result.nodes += sub.nodes
		result.rigid_bodies += sub.rigid_bodies
	return result

func settle() -> void:
	for frame in 4:
		await process_frame

func stats(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value in sorted:
		total += value
	var worst := 0.0
	var n := maxi(1,ceili(sorted.size()*0.01))
	for index in range(sorted.size()-n,sorted.size()):
		worst += sorted[index]
	return {"samples":sorted.size(),"average_ms":total/sorted.size(),"median_ms":sorted[int((sorted.size()-1)*0.5)],"p95_ms":sorted[ceili(sorted.size()*0.95)-1],"p99_ms":sorted[ceili(sorted.size()*0.99)-1],"estimated_1percent_low_fps":1000/(worst/n) if sorted.size()>=1000 and worst>0 else null}

func run() -> void:
	var rendered := DisplayServer.get_name() != "headless"
	if rendered:
		DisplayServer.window_set_size(size)
	root.size = size
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await settle()
	for cycle in cycles:
		var start := Time.get_ticks_usec()
		current_scene.get_node("MenuNavigation").navigate(&"free_flight")
		await scene_changed
		await settle()
		transitions.append({"direction":"flight","ready_plus_4frames_ms":(Time.get_ticks_usec()-start)/1000.0})
		var flight := current_scene as PlayableFlightSession
		check(flight != null,"Flight loads")
		if flight == null:
			quit(1)
			return
		var count := population(root)
		counts.append(count)
		check(count.rigid_bodies==1,"One drone per flight")
		check(count==counts[0],"No progressive flight node growth")
		check(not flight.body.armed and flight.keyboard.throttle==0,"Fresh input and arm state")
		for restart in 3:
			flight.control.request_arm()
			await create_timer(0.04).timeout
			flight.restart()
			await create_timer(0.04).timeout
			check(not flight.body.armed and flight.control.supervisor.controller.integral_nm==Vector3.ZERO,"Restart clears controller")
		check(population(root)==count,"Restart preserves node counts")
		flight.set_paused(true)
		flight.set_paused(false)
		flight.focus_changed(false)
		flight.focus_changed(true)
		flight.set_paused(false)
		check(not flight.body.armed and flight.keyboard.held.is_empty(),"Simulated focus/pause clears state")
		await create_timer(0.04).timeout # Deliver focus-loss disarm before a new explicit arm.
		if cycle%2==0:
			flight.control.request_arm()
			await create_timer(0.04).timeout
			check(flight.body.armed,"Armed teardown scenario")
		start = Time.get_ticks_usec()
		flight.return_to_menu()
		await scene_changed
		await settle()
		transitions.append({"direction":"menu","ready_plus_4frames_ms":(Time.get_ticks_usec()-start)/1000.0})
		check(not is_instance_valid(flight) and population(root).rigid_bodies==0,"No retained bodies after teardown")
	current_scene.get_node("MenuNavigation").navigate(&"free_flight")
	await scene_changed
	var flight := current_scene as PlayableFlightSession
	await create_timer(1).timeout # Warm-up excluded.
	flight.control.request_arm()
	await create_timer(0.05).timeout
	flight.keyboard.throttle = 0.20
	var tick_start := flight.body.ticks
	var wall_start := Time.get_ticks_usec()
	collecting = true
	last_usec = wall_start
	while (Time.get_ticks_usec()-wall_start)/1000000.0 < seconds:
		await process_frame
		check(flight.body.transform.is_finite() and flight.body.linear_velocity.is_finite() and flight.body.angular_velocity.is_finite(),"Finite sustained state")
	collecting = false
	var wall_s := (Time.get_ticks_usec()-wall_start)/1000000.0
	var simulated_s := (flight.body.ticks-tick_start)/120.0
	var physics_summary := stats(physics_ms)
	physics_summary.erase("estimated_1percent_low_fps") # Not a rendering FPS distribution.
	report = {"mode":"rendered_engine_timing" if rendered else "headless_stability_only","resolution":str(root.size),"engine":Engine.get_version_info().string,"cpu":OS.get_processor_name(),"gpu":RenderingServer.get_video_adapter_name() if rendered else "unavailable","vsync_mode":DisplayServer.window_get_vsync_mode() if rendered else null,"duration_wall_s":wall_s,"simulation_s":simulated_s,"simulation_to_wall_ratio":simulated_s/wall_s,"engine_reported_fps":Engine.get_frames_per_second(),"frame_intervals":stats(frame_ms),"physics_process_monitor":physics_summary,"transitions":transitions,"flight_counts":counts,"static_engine_bytes":OS.get_static_memory_usage(),"hardware_utilization_vram_presentation":"unavailable","failures":failures}
	var memory: Array = []
	var exit_code := OS.execute("powershell.exe",["-NoProfile","-Command","Get-Process -Id %d | Select-Object WorkingSet64,PrivateMemorySize64,PeakWorkingSet64 | ConvertTo-Json -Compress" % OS.get_process_id()],memory)
	report.windows_process_memory = JSON.parse_string("".join(memory)) if exit_code==0 else null
	print("DIAGNOSTIC_JSON: "+JSON.stringify(report))
	print("%s: Stage 6 diagnostics (%d cycles, %d frame samples)" % ["PASS" if failures.is_empty() else "FAIL",cycles,frame_ms.size()])
	quit(0 if failures.is_empty() else 1)
