class_name DroneRigidBody
extends RigidBody3D
## Configuration is snapshotted at startup. Forces use SI units, world axes.
signal sampled
signal test_reset_applied
@export var parameters: DroneParameters
var armed: bool = false
var rotor_speeds := Vector4.ZERO
var applied_thrusts_n := Vector4.ZERO
var demand_n := Vector4.ZERO
var snapshot: Dictionary = {}
var ticks: int = 0
var _p: DroneParameters
var _positions: PackedVector3Array
var _reset: Dictionary = {}

func _ready() -> void:
	if not global_basis.get_scale().is_equal_approx(Vector3.ONE) or Engine.physics_ticks_per_second != DroneParameters.PHYSICS_HZ:
		push_error("Drone requires unit transform scale and 120 Hz physics")
		freeze = true
		return
	if parameters == null or not parameters.validation_errors().is_empty():
		push_error("Drone requires valid parameters")
		freeze = true
		return
	_p = parameters.duplicate() as DroneParameters
	_positions = FlightConventions.motor_positions(_p.motor_diagonal_m)
	mass = _p.mass_kg
	inertia = _p.inertia_kg_m2
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.ZERO
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	can_sleep = false
	continuous_cd = true
	custom_integrator = false

func set_armed(value: bool) -> void:
	armed = value and _p != null
	if not armed:
		demand_n = Vector4.ZERO
		applied_thrusts_n = Vector4.ZERO

func set_motor_demands(thrusts_n: Vector4) -> void:
	if not thrusts_n.is_finite():
		set_armed(false)
		push_error("Nonfinite motor demand: disarmed")
		return
	for motor in 4:
		demand_n[motor] = clampf(thrusts_n[motor], 0.0, _p.max_motor_thrust_n) if armed else 0.0

## The only state-replacement API. Used exclusively for explicit test resets.
## Optional pre-spool is a test initial condition; reset always disarms.
func request_test_reset(pose: Transform3D, speeds: Vector4 = Vector4.ZERO, velocity: Vector3 = Vector3.ZERO, spin: Vector3 = Vector3.ZERO) -> void:
	assert(pose.is_finite() and speeds.is_finite() and velocity.is_finite() and spin.is_finite())
	assert(pose.basis.is_equal_approx(pose.basis.orthonormalized()))
	_reset = {"pose": pose, "speeds": speeds.clamp(Vector4.ZERO, Vector4.ONE), "velocity": velocity, "spin": spin}
	sleeping = false

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _p == null:
		return
	if not _reset.is_empty():
		state.transform = _reset.pose
		state.linear_velocity = _reset.velocity
		state.angular_velocity = _reset.spin
		rotor_speeds = _reset.speeds
		set_armed(false)
		_reset.clear()
		test_reset_applied.emit()
	elif not state.transform.is_finite() or not state.linear_velocity.is_finite() or not state.angular_velocity.is_finite():
		set_armed(false)
		push_error("Nonfinite drone state")
		return
	ticks += 1
	snapshot = {"pose": state.transform, "velocity": state.linear_velocity, "spin": state.angular_velocity, "step": state.step, "inverse_inertia": state.inverse_inertia}
	# Start-of-step observation after reset, before forces. Test commands received
	# synchronously here affect this step, avoiding an unpowered reset tick.
	sampled.emit()
	var basis := state.transform.basis.orthonormalized()
	for motor in 4:
		var target := MotorModel.speed_target(demand_n[motor], _p.max_motor_thrust_n) if armed else 0.0
		rotor_speeds[motor] = MotorModel.advance_speed(rotor_speeds[motor], target, state.step, _p.spool_up_s, _p.spool_down_s)
		# Hard force gate: residual rotor speed cannot produce disarmed lift/torque.
		applied_thrusts_n[motor] = MotorModel.thrust(rotor_speeds[motor], _p.max_motor_thrust_n) if armed else 0.0
		state.apply_force(basis * Vector3.UP * applied_thrusts_n[motor], basis * _positions[motor])
		state.apply_torque(basis * Vector3.UP * MotorModel.reaction_torque(applied_thrusts_n[motor], _p.max_motor_thrust_n, _p.reaction_torque_per_thrust_m, FlightConventions.REACTION_SIGNS[motor]))
	state.apply_central_force(basis * AerodynamicDrag.force_body(basis.transposed() * state.linear_velocity, _p.air_density_kg_m3, _p.drag_area_m2))
	state.apply_torque(basis * AerodynamicDrag.torque_body(basis.transposed() * state.angular_velocity, _p.angular_drag_nm_s))
