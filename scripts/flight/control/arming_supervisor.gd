class_name ArmingSupervisor
extends RefCounted
## Commands are typed values, no input-device dependencies. Arm is a one-shot action.
enum State { DISARMED, ARMED }
var state: State = State.DISARMED
var controller := AcroRateController.new()
var mixer_evaluations: int = 0
var last_reason: String = "startup"
var telemetry: Dictionary = {}

func disarm(reason: String = "explicit") -> void:
	state = State.DISARMED
	controller.reset()
	telemetry = {}
	last_reason = reason

func reset() -> void:
	disarm("reset")

func step(sticks: Vector3, throttle: float, arm_request: bool, disarm_request: bool, available: bool, omega: Vector3, speeds: Vector4, dt: float, p: DroneParameters) -> Vector4:
	var valid := sticks.is_finite() and is_finite(throttle) and throttle >= 0 and throttle <= 1 and omega.is_finite() and speeds.is_finite() and is_finite(dt) and absf(dt - DroneParameters.TEST_STEP_S) < 1e-6
	valid = valid and sticks.abs().x <= 1 and sticks.abs().y <= 1 and sticks.abs().z <= 1
	valid = valid and speeds == speeds.clamp(Vector4.ZERO, Vector4.ONE)
	valid = valid and p != null and p.validation_errors().is_empty() and controller.settings.valid()
	if not valid or not available or disarm_request:
		disarm("invalid input" if not valid else ("unavailable" if not available else "explicit"))
		return Vector4.ZERO
	if state == State.DISARMED:
		if not arm_request or throttle > controller.settings.arm_throttle_threshold:
			disarm("arm rejected" if arm_request else "disarmed")
			return Vector4.ZERO
		controller.reset()
		state = State.ARMED
		last_reason = "explicit arm"
	var output := controller.evaluate(sticks, omega, dt, controller.settings.authority_nm(p))
	if not output.valid:
		disarm("nonfinite controller")
		return Vector4.ZERO
	mixer_evaluations += 1
	var allocation := QuadMotorMixer.mix(MotorModel.throttle_to_collective(throttle, p.max_motor_thrust_n), output.requested_nm, p)
	if not allocation.valid:
		disarm("invalid allocation")
		return Vector4.ZERO
	var modeled_thrust := Vector4.ZERO
	for motor in 4:
		var target := MotorModel.speed_target(allocation.thrusts_n[motor], p.max_motor_thrust_n)
		var next_speed := MotorModel.advance_speed(speeds[motor], target, dt, p.spool_up_s, p.spool_down_s)
		modeled_thrust[motor] = MotorModel.thrust(next_speed, p.max_motor_thrust_n)
	var modeled := QuadMotorMixer.wrench(modeled_thrust, p)
	controller.track(output, allocation, modeled.torque_nm, dt)
	telemetry = {"pid": output, "allocation": allocation, "modeled_thrust_n": modeled_thrust, "modeled_torque_nm": modeled.torque_nm, "integral_nm": controller.integral_nm}
	return allocation.thrusts_n
