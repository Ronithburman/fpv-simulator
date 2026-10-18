class_name AcroRateController
extends RefCounted
var settings := AcroSettings.new()
var integral_nm := Vector3.ZERO
var derivative_nm := Vector3.ZERO
var filtered_acceleration := Vector3.ZERO
var _previous_omega := Vector3.ZERO
var _history_valid := false
var evaluations: int = 0

func reset() -> void:
	integral_nm = Vector3.ZERO
	derivative_nm = Vector3.ZERO
	filtered_acceleration = Vector3.ZERO
	_previous_omega = Vector3.ZERO
	_history_valid = false

func rate_target(sticks: Vector3) -> Vector3:
	var shaped := Vector3.ZERO
	for axis in 3:
		var s := clampf(sticks[axis], -1, 1)
		shaped[axis] = ((1-settings.expo[axis])*s + settings.expo[axis]*s*s*s) * settings.max_rates_rad_s[axis]
	return FlightConventions.pilot_rates_to_body(shaped.x, shaped.y, shaped.z)

func evaluate(sticks: Vector3, omega: Vector3, dt: float, limit_nm: Vector3) -> Dictionary:
	evaluations += 1
	if not settings.valid() or not sticks.is_finite() or not omega.is_finite() or not is_finite(dt) or dt <= 0 or not limit_nm.is_finite() or limit_nm.x <= 0 or limit_nm.y <= 0 or limit_nm.z <= 0:
		return _invalid_output()
	var target := rate_target(sticks)
	var error := target - omega
	if _history_valid:
		var raw_acceleration := (omega - _previous_omega) / dt
		var alpha := 1.0 - exp(-TAU * settings.derivative_cutoff_hz * dt)
		filtered_acceleration += alpha * (raw_acceleration - filtered_acceleration)
	else:
		filtered_acceleration = Vector3.ZERO
	_previous_omega = omega
	_history_valid = true
	derivative_nm = -settings.kd * filtered_acceleration
	var raw := settings.kp * error + integral_nm + derivative_nm
	if not raw.is_finite():
		return _invalid_output()
	return {"valid": true, "error": error, "target": target, "raw_nm": raw, "requested_nm": raw.clamp(-limit_nm, limit_nm), "d_nm": derivative_nm}

func _invalid_output() -> Dictionary:
	reset()
	return {"valid": false, "error": Vector3.ZERO, "target": Vector3.ZERO, "raw_nm": Vector3.ZERO, "requested_nm": Vector3.ZERO, "d_nm": Vector3.ZERO}

## Same-step feedback: allocated torque vs predicted post-spool motor torque.
## Integral update is used on the NEXT evaluation, avoiding an algebraic loop.
func track(output: Dictionary, allocation: Dictionary, motor_torque_nm: Vector3, dt: float) -> void:
	var clipped: Vector3 = output.raw_nm - output.requested_nm
	var residual: Vector3 = allocation.torque_error_nm if allocation.saturated else Vector3.ZERO
	var unavailable := clipped + residual
	# Match the mixer's torque tolerance; collective-only saturation can leave
	# roundoff residuals that must not suppress attainable integral growth.
	for axis in 3:
		if absf(unavailable[axis]) <= 1e-6:
			unavailable[axis] = 0.0
	var lag: Vector3 = allocation.achieved_torque_nm - motor_torque_nm
	for axis in 3:
		if settings.ki[axis] == 0.0:
			integral_nm[axis] = 0.0
			continue
		var growth: float = settings.ki[axis] * output.error[axis]
		if growth * unavailable[axis] > 0:
			growth = 0.0
		elif growth * lag[axis] > 0:
			# Never freeze ordinary attainable changes. Large lag slows integration;
			# as motors catch up, full integration automatically returns.
			growth *= settings.lag_allowance_nm / (settings.lag_allowance_nm + absf(lag[axis]))
		var correction := clampf(-settings.back_calculation_per_s * unavailable[axis], -settings.max_back_calculation_nm_s, settings.max_back_calculation_nm_s)
		integral_nm[axis] = clampf(integral_nm[axis] + (growth + correction)*dt, -settings.integral_limit_nm[axis], settings.integral_limit_nm[axis])
