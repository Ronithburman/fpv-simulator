class_name FlightConventions
extends RefCounted
## Right-handed body frame: +X right, +Y up, -Z forward.
## Motor order: front-left, front-right, rear-right, rear-left.
const REACTION_SIGNS := Vector4(1, -1, 1, -1)

static func pilot_rates_to_body(roll_right: float, pitch_down: float, yaw_right: float) -> Vector3:
	var rates := Vector3(-pitch_down, -yaw_right, -roll_right)
	return rates if rates.is_finite() else Vector3.ZERO

static func motor_positions(diagonal_m: float) -> PackedVector3Array:
	if not is_finite(diagonal_m) or diagonal_m <= 0.0:
		return PackedVector3Array()
	var arm := diagonal_m / (2.0 * sqrt(2.0))
	return PackedVector3Array([Vector3(-arm, 0, -arm), Vector3(arm, 0, -arm), Vector3(arm, 0, arm), Vector3(-arm, 0, arm)])
