extends SceneTree
var failures := 0
var checks := 0
var drone: DroneRigidBody
var p: DroneParameters
var results: Dictionary = {}
const STEP := 1.0 / 120.0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func advance(count: int) -> void:
	for tick in count:
		await drone.sampled

func reset_at(basis: Basis = Basis.IDENTITY, speeds: Vector4 = Vector4.ZERO, velocity: Vector3 = Vector3.ZERO, spin: Vector3 = Vector3.ZERO, altitude: float = 20.0) -> void:
	drone.request_test_reset(Transform3D(basis, Vector3(0, altitude, 0)), speeds, velocity, spin)
	await drone.sampled

func run() -> void:
	check(Engine.physics_ticks_per_second == 120, "120 Hz configured")
	check(ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics", "Jolt selected")
	p = load("res://data/drones/prototype_5_inch.tres").duplicate() as DroneParameters
	drone = load("res://scenes/flight/drone_test_body.tscn").instantiate() as DroneRigidBody
	drone.parameters = p
	drone.position = Vector3(3,20,4)
	root.add_child(drone)
	await reset_at()
	var visuals := drone.get_node("GrayboxVisuals")
	var motor_positions := FlightConventions.motor_positions(p.motor_diagonal_m)
	for motor in 4:
		var arm := visuals.get_child(1 + motor * 2) as MeshInstance3D
		check((-arm.basis.z).dot(motor_positions[motor].normalized()) > 0.999, "Arm local direction matches motor")
		var prop := visuals.get_child(2 + motor * 2) as MeshInstance3D
		check(prop.position.is_equal_approx(motor_positions[motor] + Vector3(0,0.012,0)), "Visual motor matches geometry")
	check(not drone.armed, "Disarmed startup")
	check(absf(drone.snapshot.step - STEP) < 1e-8, "Actual solver step")
	check((drone.snapshot.inverse_inertia - Vector3.ONE / p.inertia_kg_m2).length() < 0.01, "Jolt uses explicit inertia")
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var hover := p.mass_kg * gravity / 4.0
	var speed := MotorModel.speed_target(hover, p.max_motor_thrust_n)
	# Zero initial velocity: first increment is unaffected by quadratic drag.
	await advance(1)
	check(absf(drone.snapshot.velocity.y + gravity * STEP) < 0.001, "Gravity initial acceleration")
	await advance(59)
	results.gravity_velocity_0_5s = drone.snapshot.velocity.y
	check(drone.snapshot.velocity.y < -4.5 and drone.snapshot.velocity.y > -gravity * 0.51, "Gravity fall with drag")
	await reset_at(Basis.IDENTITY, Vector4.ONE * speed)
	drone.set_armed(true)
	drone.set_motor_demands(Vector4.ONE * hover)
	var initial_y: float = drone.snapshot.pose.origin.y
	await advance(1200)
	var drift: float = drone.snapshot.pose.origin.y - initial_y
	results.hover = {"duration_s": 10.0, "altitude_drift_m": drift, "vertical_velocity_m_s": drone.snapshot.velocity.y, "gravity_m_s2": gravity}
	check(absf(drift) < 0.005, "10 second pre-spooled hover drift <5mm")
	check(drone.snapshot.spin.length() < 0.0001, "Symmetric motors have no rotation")
	for axis in 3:
		for direction in [-1.0, 1.0]:
			var torque := Vector3.ZERO
			torque[axis] = 0.01 * direction
			var allocation := QuadMotorMixer.mix(hover * 4.0, torque, p)
			var speeds := Vector4.ZERO
			for motor in 4:
				speeds[motor] = MotorModel.speed_target(allocation.thrusts_n[motor], p.max_motor_thrust_n)
			# Rotated start tests both force lever arms and torque world mapping.
			var orientation := Basis.from_euler(Vector3(0.2, 0.7, -0.3))
			await reset_at(orientation, speeds)
			drone.set_armed(true)
			drone.set_motor_demands(allocation.thrusts_n)
			await advance(12)
			var local_spin: Vector3 = orientation.transposed() * drone.snapshot.spin
			var expected := torque[axis] / p.inertia_kg_m2[axis] * 0.1
			check(absf(local_spin[axis] - expected) < absf(expected) * 0.12, "Axis %d sign %s measured torque/inertia" % [axis, direction])
			results["axis_%d_sign_%s" % [axis, direction]] = str(local_spin)
	# Tilted symmetric lift must follow local up, without artificial leveling.
	var tilt := Basis(Vector3.FORWARD, PI / 2)
	await reset_at(tilt, Vector4.ONE * speed)
	drone.set_armed(true)
	drone.set_motor_demands(Vector4.ONE * hover)
	await advance(12)
	check(drone.snapshot.velocity.x > 0.8 and drone.snapshot.velocity.y < -0.8, "Tilted thrust is world +X; gravity stays -Y")
	check(drone.snapshot.spin.length() < 0.0001, "No hidden leveling")
	await reset_at()
	drone.set_armed(true)
	drone.set_motor_demands(Vector4(-1, 90, 8, 8))
	check(drone.demand_n == Vector4(0,8,8,8), "Integration demands remain bounded")
	drone.set_motor_demands(Vector4.ONE * 8.0)
	await advance(12)
	check(absf(drone.rotor_speeds.x - (1.0 - exp(-0.1 / p.spool_up_s))) < 1e-5, "Spool-up analytic response")
	var previous_speed := drone.rotor_speeds.x
	drone.set_armed(false)
	drone.set_motor_demands(Vector4.ONE * 8.0)
	await advance(12)
	check(drone.applied_thrusts_n == Vector4.ZERO and drone.demand_n == Vector4.ZERO, "Disarmed force gate ignores demand")
	check(absf(drone.rotor_speeds.x - previous_speed * exp(-0.1 / p.spool_down_s)) < 1e-5, "Spool-down continues behind gate")
	await reset_at(Basis.IDENTITY, Vector4.ONE)
	drone.set_motor_demands(Vector4.ONE * 8.0)
	await advance(1)
	check(absf(drone.snapshot.velocity.y + gravity * STEP) < 0.001 and drone.snapshot.spin.length() < 1e-6, "Disarmed spinning motors fall without reaction torque")
	await reset_at()
	check(drone.rotor_speeds == Vector4.ZERO and drone.demand_n == Vector4.ZERO and not drone.armed, "Reset clears motor state and disarms")
	check(drone.snapshot.velocity == Vector3.ZERO and drone.snapshot.spin == Vector3.ZERO and drone.snapshot.pose.origin == Vector3(0,20,0), "Atomic reset pose and velocities")
	# Body-axis drag measured with rotated initial velocity.
	await reset_at(Basis(Vector3.UP, PI / 2), Vector4.ZERO, Vector3(10,0,0), Vector3(0,1,0))
	await advance(1)
	var expected_v := 10.0 - 0.5 * p.air_density_kg_m3 * p.drag_area_m2.z * 100.0 / p.mass_kg * STEP
	check(absf(drone.snapshot.velocity.x - expected_v) < 0.001, "Body drag transforms back to world")
	check(drone.snapshot.spin.y < 1.0, "Angular drag dissipates energy")
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(10, 0.2, 10)
	collider.shape = shape
	floor_body.add_child(collider)
	floor_body.position.y = -0.1
	root.add_child(floor_body)
	await reset_at(Basis.from_euler(Vector3(0.2,0.1,0.3)), Vector4.ZERO, Vector3.ZERO, Vector3.ZERO, 1.0)
	for tick in 600:
		await advance(1)
		check(drone.snapshot.pose.is_finite() and drone.snapshot.velocity.is_finite() and drone.snapshot.spin.is_finite(), "Finite collision state")
		check(drone.snapshot.pose.origin.y > -0.05, "No floor tunneling")
	results.collision = {"duration_s": 5.0, "rest_height_m": drone.snapshot.pose.origin.y, "speed_m_s": drone.snapshot.velocity.length(), "spin_rad_s": drone.snapshot.spin.length()}
	check(drone.snapshot.velocity.length() < 0.05 and drone.snapshot.spin.length() < 0.1, "Collision settles")
	await reset_at()
	check(drone.snapshot.velocity == Vector3.ZERO and drone.snapshot.spin == Vector3.ZERO, "Reset after collision clears velocities")
	await advance(1)
	check(absf(drone.snapshot.velocity.y + gravity * STEP) < 0.001, "Reset has no stale contact impulse")
	print("MEASUREMENTS: " + JSON.stringify(results))
	print("%s: flight integration tests (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	drone.queue_free()
	floor_body.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
