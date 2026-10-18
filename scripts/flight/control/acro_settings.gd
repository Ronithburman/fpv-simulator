class_name AcroSettings
extends Resource
## Pilot axes are roll/pitch/yaw; PID vectors are BODY X/Y/Z. All SI units.
@export var max_rates_rad_s := Vector3(6, 6, 4)
@export var expo := Vector3(0.3, 0.3, 0.3)
@export var kp := Vector3(0.025, 0.035, 0.020)
@export var ki := Vector3(0.012, 0.016, 0.010)
@export var kd := Vector3(0.0004, 0.0006, 0.00032)
@export var derivative_cutoff_hz: float = 20.0
@export var torque_limit_nm := Vector3(0.12, 0.06, 0.12)
@export var integral_limit_nm := Vector3(0.04, 0.04, 0.04)
@export var back_calculation_per_s: float = 5.0
@export var max_back_calculation_nm_s: float = 0.2
@export var lag_allowance_nm: float = 0.005
@export var arm_throttle_threshold: float = 0.05

func valid() -> bool:
	for value in [max_rates_rad_s, expo, kp, ki, kd, torque_limit_nm, integral_limit_nm]:
		if not value.is_finite() or value.x < 0 or value.y < 0 or value.z < 0:
			return false
	for axis in 3:
		if max_rates_rad_s[axis] <= 0 or max_rates_rad_s[axis] > 100 or expo[axis] > 1 or torque_limit_nm[axis] <= 0:
			return false
	for value in [derivative_cutoff_hz, back_calculation_per_s, max_back_calculation_nm_s, lag_allowance_nm, arm_throttle_threshold]:
		if not is_finite(value) or value < 0:
			return false
	return derivative_cutoff_hz > 0 and derivative_cutoff_hz < 60 and lag_allowance_nm > 0 and arm_throttle_threshold <= 1

func authority_nm(p: DroneParameters) -> Vector3:
	var a := p.motor_diagonal_m / (2.0 * sqrt(2.0))
	# Individual-axis extrema; simultaneous requests still require mixer allocation.
	return torque_limit_nm.min(Vector3(2*a, 2*p.reaction_torque_per_thrust_m, 2*a) * p.max_motor_thrust_n)
