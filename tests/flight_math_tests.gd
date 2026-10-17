extends SceneTree
var checks: int = 0
var failures: int = 0
var p: DroneParameters

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func near(actual: float, expected: float, message: String, tolerance: float = 1e-6) -> void:
	check(absf(actual - expected) <= tolerance, "%s: %s != %s" % [message, actual, expected])

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	p = load("res://data/drones/prototype_5_inch.tres") as DroneParameters
	check(p != null, "Reference resource loads")
	if p == null:
		quit(1)
		return
	check(p.validation_errors().is_empty(), "Reference parameters valid")
	near(p.mass_kg, 0.650, "Approved mass")
	near(p.motor_diagonal_m, 0.220, "Approved wheelbase")
	near(DroneParameters.TEST_STEP_S, 1.0 / 120.0, "120 Hz test timestep")
	for property in ["mass_kg", "motor_diagonal_m", "propeller_diameter_m", "max_motor_thrust_n", "reaction_torque_per_thrust_m", "spool_up_s", "spool_down_s"]:
		for bad in [0.0, -1.0, NAN, INF]:
			var invalid := p.duplicate() as DroneParameters
			invalid.set(property, bad)
			check(not invalid.validation_errors().is_empty(), "Reject invalid " + property)
	var invalid := p.duplicate() as DroneParameters
	invalid.inertia_kg_m2 = Vector3(1, 1, 3)
	check(not invalid.validation_errors().is_empty(), "Reject impossible principal inertia")
	invalid = p.duplicate() as DroneParameters
	invalid.propeller_diameter_m = 0.3
	check(not invalid.validation_errors().is_empty(), "Reject overlapping propellers")
	for property in ["inertia_kg_m2", "drag_area_m2", "angular_drag_nm_s"]:
		for bad_vector in [Vector3(-1, 1, 1), Vector3(NAN, 1, 1), Vector3(1, INF, 1)]:
			invalid = p.duplicate() as DroneParameters
			invalid.set(property, bad_vector)
			check(not invalid.validation_errors().is_empty(), "Reject invalid vector " + property)
	invalid = p.duplicate() as DroneParameters
	invalid.air_density_kg_m3 = -1
	check(not invalid.validation_errors().is_empty(), "Reject negative density")
	test_geometry_and_signs()
	test_mixer()
	test_motors()
	test_drag()
	print("%s: flight math tests (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func test_geometry_and_signs() -> void:
	var positions := FlightConventions.motor_positions(p.motor_diagonal_m)
	near(positions[0].distance_to(positions[2]), 0.220, "Diagonal motor separation")
	near(positions[0].distance_to(positions[1]), 0.220 / sqrt(2.0), "Adjacent motor separation")
	var expected_signs: Array[Vector3] = [Vector3(1, 1, -1), Vector3(1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, -1, -1)]
	for motor in 4:
		var thrusts := Vector4.ZERO
		thrusts[motor] = 1.0
		var result := QuadMotorMixer.wrench(thrusts, p)
		check(result.torque_nm.sign() == expected_signs[motor], "Single motor body torque signs %d" % motor)
	# Independent right-hand-rule checks on basis vectors, not mixer inversion.
	var right_roll := FlightConventions.pilot_rates_to_body(1, 0, 0)
	var nose_down := FlightConventions.pilot_rates_to_body(0, 1, 0)
	var right_yaw := FlightConventions.pilot_rates_to_body(0, 0, 1)
	check(right_roll.cross(Vector3.RIGHT) == Vector3.DOWN, "Right roll lowers right arm")
	check(nose_down.cross(Vector3.FORWARD) == Vector3.DOWN, "Pitch down lowers nose")
	check(right_yaw.cross(Vector3.FORWARD) == Vector3.RIGHT, "Right yaw turns nose right")
	var hover := QuadMotorMixer.wrench(Vector4.ONE * p.mass_kg * 9.81 / 4.0, p)
	near(hover.force_n.y, 6.3765, "Algebraic hover balances weight")
	check(hover.torque_nm.is_zero_approx(), "Hover has no net torque")

func test_mixer() -> void:
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for direction in [-1.0, 1.0]:
			var target: Vector3 = axis * direction * 0.02
			var result := QuadMotorMixer.mix(12.0, target, p)
			check(result.valid and not result.saturated, "Feasible axis request")
			check(result.achieved_torque_nm.is_equal_approx(target), "Mixer axis torque reconstruction")
			near(result.achieved_collective_n, 12.0, "Mixer collective reconstruction")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261017
	for sample in 200:
		var target := Vector3(rng.randf_range(-2, 2), rng.randf_range(-0.5, 0.5), rng.randf_range(-2, 2))
		var collective := rng.randf_range(-10, 50)
		var result := QuadMotorMixer.mix(collective, target, p)
		check(result.valid, "Finite randomized request")
		for motor in 4:
			check(result.thrusts_n[motor] >= 0 and result.thrusts_n[motor] <= p.max_motor_thrust_n, "Motor thrust bounded")
		check(result.achieved_torque_nm.is_equal_approx(target * result.torque_scale), "Saturation preserves torque direction")
		near(result.collective_error_n, collective - result.achieved_collective_n, "Collective residual")
		check(result.torque_error_nm.is_equal_approx(target - result.achieved_torque_nm), "Torque residual")
	var high := QuadMotorMixer.mix(100, Vector3.ZERO, p)
	check(high.saturated, "Excess collective reported")
	near(high.achieved_collective_n, 32, "Collective limit")
	near(QuadMotorMixer.mix(-10, Vector3.ZERO, p).achieved_collective_n, 0, "Negative collective bounded")
	var shifted := QuadMotorMixer.mix(0, Vector3(0.02, 0, 0), p)
	check(shifted.saturated and shifted.achieved_collective_n > 0, "Torque priority shifts collective explicitly")
	var huge := QuadMotorMixer.mix(10, Vector3(100, 100, 100), p)
	check(huge.saturated and huge.torque_scale < 1, "Impossible torque scaled")
	check(not QuadMotorMixer.mix(NAN, Vector3.ZERO, p).valid, "NaN request rejected")
	check(not QuadMotorMixer.mix(1, Vector3(INF, 0, 0), p).valid, "Infinite torque rejected")
	check(not QuadMotorMixer.mix(1, Vector3.ZERO, null).valid, "Missing parameters rejected")
	var invalid := p.duplicate() as DroneParameters
	invalid.spool_up_s = 0
	check(not QuadMotorMixer.mix(1, Vector3.ZERO, invalid).valid, "Invalid parameters fail closed")
	check(QuadMotorMixer.wrench(Vector4(-1, 20, -1, 20), p).force_n.y == 16, "Forward wrench bounds raw thrusts")

func test_motors() -> void:
	near(MotorModel.thrust(0.5, 8), 2, "Thrust is speed squared")
	near(MotorModel.throttle_to_collective(0.5, 8), 16, "Throttle requests collective, not speed")
	near(MotorModel.speed_target(2, 8), 0.5, "Inverse thrust mapping")
	near(MotorModel.thrust(2, 8), 8, "Speed bounded above")
	near(MotorModel.thrust(-1, 8), 0, "Speed bounded below")
	near(MotorModel.reaction_torque(20, 8, 0.012, -1), -0.096, "Reaction torque bounded and signed")
	var speed := 0.0
	for tick in 120:
		var previous := speed
		speed = MotorModel.advance_speed(speed, 1, DroneParameters.TEST_STEP_S, p.spool_up_s, p.spool_down_s)
		check(speed >= previous and speed <= 1, "Monotonic spool up")
		near(speed, 1.0 - exp(-float(tick + 1) / 120.0 / p.spool_up_s), "Analytic spool up")
	var start := speed
	for tick in 120:
		var previous := speed
		speed = MotorModel.advance_speed(speed, 0, DroneParameters.TEST_STEP_S, p.spool_up_s, p.spool_down_s)
		check(speed <= previous and speed >= 0, "Monotonic spool down")
		near(speed, start * exp(-float(tick + 1) / 120.0 / p.spool_down_s), "Analytic spool down")
	var full := MotorModel.advance_speed(0.1, 0.8, DroneParameters.TEST_STEP_S, 0.04, 0.06)
	var half := MotorModel.advance_speed(0.1, 0.8, DroneParameters.TEST_STEP_S / 2, 0.04, 0.06)
	half = MotorModel.advance_speed(half, 0.8, DroneParameters.TEST_STEP_S / 2, 0.04, 0.06)
	near(full, half, "Constant target timestep partition invariance")
	near(MotorModel.advance_speed(0.5, 1, 0, 0.04, 0.06), 0.5, "Zero elapsed time")
	near(MotorModel.advance_speed(0.5, 1, -1, 0.04, 0.06), 0, "Invalid elapsed time fails closed")
	near(MotorModel.advance_speed(NAN, 1, 1, 0.04, 0.06), 0, "Invalid rotor state fails closed")
	near(MotorModel.throttle_to_collective(1, 1e308), 0, "Collective overflow fails closed")
	near(MotorModel.reaction_torque(1e308, 1e308, 1e308, 1), 0, "Reaction overflow fails closed")
	near(MotorModel.speed_target(100, 8), 1, "Motor target bounded above")
	near(MotorModel.speed_target(-1, 8), 0, "Motor target bounded below")

func test_drag() -> void:
	var v := Vector3(10, -3, 5)
	var force := AerodynamicDrag.force_body(v, p.air_density_kg_m3, p.drag_area_m2)
	near(force.x, -0.735, "Quadratic drag units and magnitude")
	check(force.dot(v) < 0, "Drag removes energy")
	check(AerodynamicDrag.force_body(-v, p.air_density_kg_m3, p.drag_area_m2).is_equal_approx(-force), "Drag is odd in velocity")
	check(AerodynamicDrag.force_body(2 * v, p.air_density_kg_m3, p.drag_area_m2).is_equal_approx(4 * force), "Drag scales quadratically")
	check(AerodynamicDrag.force_body(v, 0, p.drag_area_m2) == Vector3.ZERO, "Vacuum has no drag")
	check(AerodynamicDrag.force_body(Vector3.ZERO, 1.225, p.drag_area_m2) == Vector3.ZERO, "Rest has no drag")
	check(AerodynamicDrag.force_body(Vector3(NAN, 0, 0), 1.225, p.drag_area_m2) == Vector3.ZERO, "Invalid velocity fails closed")
	check(AerodynamicDrag.torque_body(v, p.angular_drag_nm_s).dot(v) < 0, "Angular drag removes energy")
