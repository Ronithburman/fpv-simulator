class_name DroneControlAdapter
extends Node
## Start-of-step connection; no keyboard/radio, HUD, or attitude targets.
@export var body: DroneRigidBody
@export var settings: AcroSettings
var supervisor := ArmingSupervisor.new()
var sticks := Vector3.ZERO
var throttle: float = 0.0
var available: bool = true
var _arm_request := false
var _disarm_request := false
var _parameters: DroneParameters

func _ready() -> void:
	if body == null:
		push_error("Control adapter requires a drone body")
		return
	_parameters = body.parameters.duplicate() as DroneParameters
	if settings != null:
		supervisor.controller.settings = settings.duplicate() as AcroSettings
	body.sampled.connect(_step)
	body.test_reset_applied.connect(_on_reset)

func request_arm() -> void:
	_arm_request = true

func request_disarm() -> void:
	_disarm_request = true
	_arm_request = false
	supervisor.disarm()
	body.set_armed(false)

func set_available(value: bool) -> void:
	available = value
	if not value:
		request_disarm()

func reset_test(pose: Transform3D) -> void:
	_on_reset()
	body.request_test_reset(pose)

func _on_reset() -> void:
	supervisor.reset()
	sticks = Vector3.ZERO
	throttle = 0.0
	_arm_request = false
	_disarm_request = false
	body.set_armed(false)

func _step() -> void:
	# A physical disarm/reset cannot be undone by stale supervisor state.
	if supervisor.state == ArmingSupervisor.State.ARMED and not body.armed:
		_on_reset()
	var basis: Basis = body.snapshot.pose.basis.orthonormalized()
	var omega: Vector3 = basis.transposed() * body.snapshot.spin
	var targets := supervisor.step(sticks, throttle, _arm_request, _disarm_request, available, omega, body.rotor_speeds, body.snapshot.step, _parameters)
	_arm_request = false
	_disarm_request = false
	body.set_armed(supervisor.state == ArmingSupervisor.State.ARMED)
	body.set_motor_demands(targets)
