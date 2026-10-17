class_name MotorModel
extends RefCounted
## Normalized rotor speed is NOT throttle or measured RPM. State is caller-owned.

static func throttle_to_collective(throttle: float, maximum_per_motor_n: float) -> float:
	if not is_finite(throttle) or not is_finite(maximum_per_motor_n) or maximum_per_motor_n <= 0.0:
		return 0.0
	var collective := clampf(throttle, 0.0, 1.0) * 4.0 * maximum_per_motor_n
	return collective if is_finite(collective) else 0.0

static func speed_target(thrust_n: float, maximum_n: float) -> float:
	if not is_finite(thrust_n) or not is_finite(maximum_n) or maximum_n <= 0.0:
		return 0.0
	return sqrt(clampf(thrust_n / maximum_n, 0.0, 1.0))

static func thrust(normalized_speed: float, maximum_n: float) -> float:
	if not is_finite(normalized_speed) or not is_finite(maximum_n) or maximum_n <= 0.0:
		return 0.0
	var speed := clampf(normalized_speed, 0.0, 1.0)
	return maximum_n * speed * speed

static func reaction_torque(thrust_n: float, maximum_n: float, coefficient_m: float, reaction_sign: float) -> float:
	if not is_finite(thrust_n) or not is_finite(maximum_n) or maximum_n <= 0.0 or not is_finite(coefficient_m) or coefficient_m < 0.0 or absf(reaction_sign) != 1.0:
		return 0.0
	var torque := clampf(thrust_n, 0.0, maximum_n) * coefficient_m * reaction_sign
	return torque if is_finite(torque) else 0.0

static func advance_speed(current: float, target: float, dt_s: float, up_s: float, down_s: float) -> float:
	if not is_finite(current) or not is_finite(target) or not is_finite(dt_s) or dt_s < 0.0 or not is_finite(up_s) or not is_finite(down_s) or up_s <= 0.0 or down_s <= 0.0:
		return 0.0
	current = clampf(current, 0.0, 1.0)
	target = clampf(target, 0.0, 1.0)
	var tau := up_s if target > current else down_s
	return clampf(target + (current - target) * exp(-dt_s / tau), 0.0, 1.0)
