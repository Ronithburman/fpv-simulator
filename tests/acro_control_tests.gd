extends SceneTree
var checks := 0
var failures := 0
var p := DroneParameters.new()
const DT := 1.0 / 120.0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var c := AcroRateController.new()
	var limit := c.settings.authority_nm(p)
	c.evaluate(Vector3.ZERO, Vector3.ZERO, DT, limit)
	var output := c.evaluate(Vector3.ONE, Vector3.ZERO, DT, limit)
	check(output.d_nm == Vector3.ZERO, "Setpoint step has no derivative kick")
	output = c.evaluate(-Vector3.ONE, Vector3.ZERO, DT, limit)
	check(output.d_nm == Vector3.ZERO, "Setpoint reversal has no derivative kick")
	output = c.evaluate(Vector3.ZERO, Vector3.ONE, DT, limit)
	var raw_d := -c.settings.kd / DT
	check(output.d_nm.length() < raw_d.length() and output.d_nm.x < 0, "Measured derivative is filtered and opposes acceleration")
	var expected := raw_d * (1-exp(-TAU*c.settings.derivative_cutoff_hz*DT))
	check((output.d_nm-expected).length() < 1e-6, "Exact exponential filter coefficient")
	c.reset()
	output = c.evaluate(Vector3.ONE, Vector3(9,8,7), DT, limit)
	check(output.d_nm == Vector3.ZERO and c.integral_nm == Vector3.ZERO, "Reset seeds derivative from first measurement")
	check(c.rate_target(Vector3(1,0,0)).is_equal_approx(Vector3(0,0,-6)), "Pilot roll sign")
	check(c.rate_target(Vector3(0,1,0)).is_equal_approx(Vector3(-6,0,0)), "Pilot pitch sign")
	check(c.rate_target(Vector3(0,0,1)).is_equal_approx(Vector3(0,-4,0)), "Pilot yaw sign")
	for axis in 3:
		for sign_value in [-1.0, 1.0]:
			c.reset()
			var error := Vector3.ZERO
			error[axis] = sign_value * 10
			var requested := error * 0.1
			var fake := {"error": error, "raw_nm": requested, "requested_nm": requested}
			var allocation := {"saturated": true, "torque_error_nm": requested*0.5, "achieved_torque_nm": requested*0.5}
			for tick in 2400:
				c.track(fake, allocation, requested*0.25, DT)
			check(c.integral_nm[axis]*sign_value <= 0, "No outward integral growth under +/- saturation axis %d" % axis)
			check(c.integral_nm.abs()[axis] <= c.settings.integral_limit_nm[axis], "Explicit I bound")
			# Persistent attainable error resumes integration after saturation clears.
			var before: float = c.integral_nm[axis]
			fake.error = error * 0.01
			fake.raw_nm = Vector3.ZERO
			fake.requested_nm = Vector3.ZERO
			allocation = {"saturated": false, "torque_error_nm": Vector3.ZERO, "achieved_torque_nm": Vector3.ZERO}
			for tick in 120:
				c.track(fake, allocation, Vector3.ZERO, DT)
			check((c.integral_nm[axis]-before)*sign_value > 0.0005, "Integration resumes after saturation")
			c.reset()
			fake.raw_nm = requested
			fake.requested_nm = requested
			allocation.achieved_torque_nm = requested
			for tick in 120:
				c.track(fake, allocation, Vector3.ZERO, DT)
			check(c.integral_nm[axis]*sign_value > 0 and c.integral_nm.abs()[axis] < 0.0001, "Large motor lag attenuates but does not freeze I")
	# Integration under collective-only saturation must not freeze available torque.
	c.reset()
	c.track({"error": Vector3.ONE, "raw_nm": Vector3.ZERO, "requested_nm": Vector3.ZERO}, {"saturated": true, "torque_error_nm": Vector3.ZERO, "achieved_torque_nm": Vector3.ZERO}, Vector3.ZERO, DT)
	check(c.integral_nm.x > 0, "Collective-only saturation does not freeze torque integrator")
	c.reset()
	c.track({"error": Vector3.ONE, "raw_nm": Vector3.ZERO, "requested_nm": Vector3.ZERO}, {"saturated": true, "torque_error_nm": Vector3.ONE * 1e-8, "achieved_torque_nm": Vector3.ZERO}, Vector3.ZERO, DT)
	check(c.integral_nm.x > 0, "Mixer roundoff during collective saturation does not freeze I")
	var s := ArmingSupervisor.new()
	for throttle in [0.0, 0.8]:
		check(s.step(Vector3.ONE, throttle, false, false, true, Vector3.ZERO, Vector4.ONE, DT, p) == Vector4.ZERO, "Disarmed full-stick gate")
	check(s.controller.evaluations == 0 and s.mixer_evaluations == 0, "Disarmed bypasses PID and mixer")
	check(s.step(Vector3.ONE, 0.2, true, false, true, Vector3.ZERO, Vector4.ZERO, DT, p) == Vector4.ZERO, "Unsafe arm rejected")
	check(s.controller.evaluations == 0 and s.mixer_evaluations == 0, "Rejected arm never evaluates control")
	s.step(Vector3.ZERO, 0.0, true, false, true, Vector3.ZERO, Vector4.ZERO, DT, p)
	check(s.state == ArmingSupervisor.State.ARMED, "Explicit safe arm accepted")
	s.step(Vector3.ONE, 0.2, false, false, true, Vector3.ZERO, Vector4.ZERO, DT, p)
	check(not s.telemetry.is_empty(), "Armed control runs")
	s.step(Vector3.ONE, 0.2, false, false, false, Vector3.ZERO, Vector4.ZERO, DT, p)
	check(s.state == ArmingSupervisor.State.DISARMED and s.controller.integral_nm == Vector3.ZERO, "Availability loss clears state")
	s.step(Vector3.ONE, 0.0, false, false, true, Vector3.ZERO, Vector4.ZERO, DT, p)
	check(s.state == ArmingSupervisor.State.DISARMED, "Reconnection never arms")
	for bad in [NAN, INF, -1.0, 2.0]:
		check(s.step(Vector3.ZERO, bad, true, false, true, Vector3.ZERO, Vector4.ZERO, DT, p) == Vector4.ZERO and s.state == ArmingSupervisor.State.DISARMED, "Invalid throttle rejects arm")
	for bad_stick in [Vector3(NAN,0,0), Vector3(2,0,0)]:
		check(s.step(bad_stick, 0, true, false, true, Vector3.ZERO, Vector4.ZERO, DT, p) == Vector4.ZERO, "Invalid stick rejects arm")
	check(s.step(Vector3.ZERO, 0, true, false, true, Vector3(INF,0,0), Vector4.ZERO, DT, p) == Vector4.ZERO, "Invalid feedback rejects arm")
	check(s.step(Vector3.ZERO, 0, true, false, true, Vector3.ZERO, Vector4(NAN,0,0,0), DT, p) == Vector4.ZERO, "Invalid rotor feedback rejects arm")
	# Real mixer and spool model with fixed measured rates: prolonged unattainable
	# command, abrupt reversal and recovery. Physical parameters remain unchanged.
	for sign_value in [-1.0, 1.0]:
		s.reset()
		s.step(Vector3.ZERO, 0, true, false, true, Vector3.ZERO, Vector4.ZERO, DT, p)
		var speeds := Vector4.ZERO
		for tick in 1200:
			var sticks: Vector3 = Vector3.ONE * sign_value * (1.0 if tick < 600 else -1.0)
			var targets := s.step(sticks, 0.2, false, false, true, Vector3.ZERO, speeds, DT, p)
			for motor in 4:
				speeds[motor] = MotorModel.advance_speed(speeds[motor], MotorModel.speed_target(targets[motor], p.max_motor_thrust_n), DT, p.spool_up_s, p.spool_down_s)
			check(s.controller.integral_nm.is_finite() and s.controller.integral_nm.abs().x <= 0.04 and s.controller.integral_nm.abs().y <= 0.04 and s.controller.integral_nm.abs().z <= 0.04, "Reversal/spool integral finite and bounded")
			var actual := Vector4.ZERO
			for motor in 4:
				actual[motor] = MotorModel.thrust(speeds[motor], p.max_motor_thrust_n)
			check(actual.is_equal_approx(s.telemetry.modeled_thrust_n), "Same-step prediction matches advanced motors")
		s.step(Vector3.ONE, 0.2, false, true, true, Vector3.ZERO, speeds, DT, p)
		check(s.state == ArmingSupervisor.State.DISARMED and s.controller.integral_nm == Vector3.ZERO, "Disarm under prolonged demand resets I")
	# Deliberately exercise the REAL mixer's coupled-axis saturation, distinct from
	# controller torque clipping. These stress gains do not change default tuning.
	s = ArmingSupervisor.new()
	s.controller.settings.kp = Vector3.ONE
	s.controller.settings.torque_limit_nm = Vector3.ONE * 10
	for direction in [-1.0, 1.0]:
		s.reset()
		s.step(Vector3.ZERO, 0, true, false, true, Vector3.ZERO, Vector4.ZERO, DT, p)
		var saw_saturation := false
		for tick in 600:
			s.step(Vector3.ONE * direction, 0.2, false, false, true, Vector3.ZERO, Vector4.ZERO, DT, p)
			saw_saturation = saw_saturation or s.telemetry.allocation.saturated
		check(saw_saturation, "Real coupled mixer saturation exercised")
		var target: Vector3 = s.telemetry.pid.target
		for axis in 3:
			check(s.controller.integral_nm[axis]*target[axis] <= 0, "Real mixer blocks outward windup on every axis")
		s.step(Vector3.ONE, 0.2, false, true, true, Vector3.ZERO, Vector4.ONE, DT, p)
		check(s.controller.integral_nm == Vector3.ZERO and s.controller.derivative_nm == Vector3.ZERO, "Disarm during real saturation clears PID")
	c = AcroRateController.new()
	for tick in 240:
		var omega := Vector3.ONE * (1.0 if tick % 2 == 0 else -1.0)
		output = c.evaluate(Vector3.ZERO, omega, DT, limit)
		check(output.d_nm.is_finite() and output.d_nm.length() < (c.settings.kd * (2.0/DT)).length(), "Alternating measured noise remains filtered and finite")
	check(not c.evaluate(Vector3.ZERO, Vector3.ZERO, 0, limit).valid and c.derivative_nm == Vector3.ZERO, "Standalone controller rejects zero dt safely")
	c.settings.ki = Vector3.ZERO
	c.track({"error": Vector3.ONE, "raw_nm": Vector3.ONE, "requested_nm": Vector3.ZERO}, {"saturated": true, "torque_error_nm": Vector3.ZERO, "achieved_torque_nm": Vector3.ZERO}, Vector3.ZERO, DT)
	check(c.integral_nm == Vector3.ZERO, "Zero Ki disables I including back-calculation")
	print("%s: acro pure tests (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
