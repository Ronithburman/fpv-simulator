extends SceneTree
var checks := 0
var failures := 0
var body: DroneRigidBody
var adapter: DroneControlAdapter
var measurements: Array = []
const DT := 1.0/120.0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func ticks(count: int) -> void:
	for tick in count:
		await body.sampled

func fresh() -> void:
	adapter.reset_test(Transform3D(Basis.from_euler(Vector3(0.2,0.5,0.1)), Vector3(0,100,0)))
	await ticks(1)
	adapter.request_arm()
	await ticks(1)
	adapter.throttle = 0.2

func local_rate() -> Vector3:
	return body.snapshot.pose.basis.transposed() * body.snapshot.spin

func run() -> void:
	body = load("res://scenes/flight/drone_test_body.tscn").instantiate()
	root.add_child(body)
	adapter = DroneControlAdapter.new()
	adapter.body = body
	root.add_child(adapter)
	await ticks(2)
	adapter.sticks = Vector3.ONE
	adapter.throttle = 0.8
	await ticks(3)
	check(body.demand_n == Vector4.ZERO and body.applied_thrusts_n == Vector4.ZERO, "Disarmed full sticks no physical force")
	adapter.request_arm()
	await ticks(2)
	check(not body.armed and adapter.supervisor.mixer_evaluations == 0, "Unsafe arm physical gate")
	for pilot_axis in 3:
		for sign_value in [-1.0, 1.0]:
			await fresh()
			await ticks(36)
			var command := Vector3.ZERO
			command[pilot_axis] = sign_value * 0.35
			adapter.sticks = command
			var target := adapter.supervisor.controller.rate_target(command)
			var axis := target.abs().max_axis_index()
			var magnitude := absf(target[axis])
			var trace: Array[float] = []
			var predicted: Vector4 = adapter.supervisor.telemetry.modeled_thrust_n
			for tick in 240:
				await ticks(1)
				check(body.applied_thrusts_n.is_equal_approx(predicted), "Prior prediction matches physically applied motor thrust")
				predicted = adapter.supervisor.telemetry.modeled_thrust_n
				trace.append(local_rate()[axis]*signf(target[axis]))
				check(local_rate().is_finite() and body.demand_n.is_finite(), "Finite rate/targets")
			var ten := -1.0
			var ninety := -1.0
			var last_outside := -1
			var peak := 0.0
			for tick in trace.size():
				if ten < 0 and trace[tick] >= 0.1*magnitude:
					ten = (tick+1)*DT
				if ninety < 0 and trace[tick] >= 0.9*magnitude:
					ninety = (tick+1)*DT
				if absf(trace[tick]-magnitude) > 0.05*magnitude:
					last_outside = tick
				peak = maxf(peak, trace[tick])
			var error: float = magnitude - trace.back()
			measurements.append({"pilot_axis": pilot_axis, "sign": sign_value, "target_rad_s": magnitude, "rise_10_90_s": ninety-ten if ninety >= 0 else -1, "overshoot_percent": maxf(0, (peak/magnitude-1)*100), "settling_5percent_s": (last_outside+2)*DT if last_outside < 239 else -1, "final_error_rad_s": error, "duration_s": 2.0})
			check(ninety > 0 and ninety < 0.8, "Correct direction and 90% response within 0.8s")
			check(absf(error) < 0.08 and peak < magnitude*1.5, "Steady error <0.08 rad/s; overshoot <50%")
			adapter.sticks = Vector3.ZERO
			await ticks(180)
			check(local_rate().length() < 0.08, "Zero target arrests rotation")
			if pilot_axis != 2:
				check(body.snapshot.pose.basis.y.dot(Vector3.UP) < 0.95, "Rate stop does not return attitude to level")
	# Disarm during startup, residual speed must not create force.
	await fresh()
	adapter.sticks = Vector3.ONE
	await ticks(5)
	adapter.request_disarm()
	await ticks(2)
	check(body.rotor_speeds.length() > 0 and body.applied_thrusts_n == Vector4.ZERO and body.demand_n == Vector4.ZERO, "Spooling disarm gates residual speed")
	check(adapter.supervisor.controller.integral_nm == Vector3.ZERO, "Physical disarm resets PID")
	await fresh()
	adapter.sticks = Vector3.ONE
	await ticks(20)
	adapter.set_available(false)
	await ticks(2)
	adapter.set_available(true)
	await ticks(2)
	check(not body.armed and body.applied_thrusts_n == Vector4.ZERO, "Focus loss/reconnect remains disarmed")
	await fresh()
	adapter.sticks = Vector3.ONE
	await ticks(12)
	check(adapter.supervisor.controller.integral_nm.length() > 1e-6, "Reset scenario has accumulated integral")
	body.request_test_reset(Transform3D(Basis.IDENTITY, Vector3(0,100,0)))
	await ticks(1)
	check(not body.armed and body.rotor_speeds == Vector4.ZERO and adapter.supervisor.controller.integral_nm == Vector3.ZERO and adapter.supervisor.controller.derivative_nm == Vector3.ZERO, "Direct physical reset clears complete control state")
	adapter.throttle = NAN
	adapter.request_arm()
	await ticks(2)
	check(not body.armed and body.applied_thrusts_n == Vector4.ZERO, "Nonfinite command safe physical disarm")
	await fresh()
	adapter.supervisor.controller.settings.kp = Vector3.ONE
	adapter.supervisor.controller.settings.torque_limit_nm = Vector3.ONE * 10
	adapter.sticks = Vector3.ONE
	await ticks(1)
	check(adapter.supervisor.telemetry.allocation.saturated, "Physical rig reaches real mixer saturation")
	adapter.request_disarm()
	await ticks(2)
	check(body.applied_thrusts_n == Vector4.ZERO and body.demand_n == Vector4.ZERO and adapter.supervisor.controller.integral_nm == Vector3.ZERO, "Disarm during saturation clears motor and PID demands")
	print("ACRO MEASUREMENTS: " + JSON.stringify(measurements))
	print("%s: acro Jolt tests (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	adapter.queue_free()
	body.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
