class_name QuadMotorMixer
extends RefCounted

## Returns forces in N and body torques in N.m; no scene or engine state.
static func wrench(thrusts: Vector4, parameters: DroneParameters) -> Dictionary:
	if parameters == null or not parameters.validation_errors().is_empty() or not thrusts.is_finite():
		return {"valid": false, "force_n": Vector3.ZERO, "torque_nm": Vector3.ZERO}
	var force := Vector3.ZERO
	var torque := Vector3.ZERO
	var positions := FlightConventions.motor_positions(parameters.motor_diagonal_m)
	for index in 4:
		var thrust := clampf(thrusts[index], 0.0, parameters.max_motor_thrust_n)
		var rotor_force := Vector3.UP * thrust
		force += rotor_force
		torque += positions[index].cross(rotor_force)
		torque += Vector3.UP * FlightConventions.REACTION_SIGNS[index] * parameters.reaction_torque_per_thrust_m * thrust
	if not force.is_finite() or not torque.is_finite():
		return {"valid": false, "force_n": Vector3.ZERO, "torque_nm": Vector3.ZERO}
	return {"valid": true, "force_n": force, "torque_nm": torque}

## Torque-priority allocation: scale differential span, then shift collective.
## Does not implement arming: the later session gate must bypass this when disarmed.
static func mix(collective_n: float, torque_nm: Vector3, parameters: DroneParameters) -> Dictionary:
	var invalid := {"valid": false, "saturated": true, "thrusts_n": Vector4.ZERO, "achieved_collective_n": 0.0, "achieved_torque_nm": Vector3.ZERO, "torque_scale": 0.0, "collective_error_n": 0.0, "torque_error_nm": Vector3.ZERO}
	if parameters == null or not parameters.validation_errors().is_empty() or not is_finite(collective_n) or not torque_nm.is_finite():
		return invalid
	var a := parameters.motor_diagonal_m / (2.0 * sqrt(2.0))
	var x := torque_nm.x / (4.0 * a)
	var z := torque_nm.z / (4.0 * a)
	var y := torque_nm.y / (4.0 * parameters.reaction_torque_per_thrust_m)
	# Inverse of columns [1, -r.z, reaction_sign*kQ, r.x].
	var differential := Vector4(x - z + y, x + z - y, -x + z + y, -x - z - y)
	if not differential.is_finite():
		return invalid
	var low := minf(minf(differential.x, differential.y), minf(differential.z, differential.w))
	var high := maxf(maxf(differential.x, differential.y), maxf(differential.z, differential.w))
	var span := high - low
	if not is_finite(span):
		return invalid
	var scale_factor := 1.0 if span <= parameters.max_motor_thrust_n else parameters.max_motor_thrust_n / span
	differential *= scale_factor
	low *= scale_factor
	high *= scale_factor
	var collective_per_motor := clampf(collective_n / 4.0, -low, parameters.max_motor_thrust_n - high)
	var outputs := Vector4.ZERO
	for index in 4:
		outputs[index] = clampf(collective_per_motor + differential[index], 0.0, parameters.max_motor_thrust_n)
	var achieved := wrench(outputs, parameters)
	if not achieved.valid:
		return invalid
	var force_error: float = collective_n - achieved.force_n.y
	var torque_error: Vector3 = torque_nm - achieved.torque_nm
	return {"valid": true, "saturated": absf(force_error) > 1e-6 or torque_error.length() > 1e-6, "thrusts_n": outputs, "achieved_collective_n": achieved.force_n.y, "achieved_torque_nm": achieved.torque_nm, "torque_scale": scale_factor, "collective_error_n": force_error, "torque_error_nm": torque_error}
