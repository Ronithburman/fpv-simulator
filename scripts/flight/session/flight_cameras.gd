class_name FlightCameras
extends Node3D
@export var vertical_fov_degrees := 75.0
var tilt_degrees := 20.0
var body: DroneRigidBody
var fpv: Camera3D
var chase: Camera3D

func setup(drone: DroneRigidBody) -> void:
	body = drone
	fpv = Camera3D.new()
	body.add_child(fpv)
	fpv.position = Vector3(0,0.025,-0.07)
	fpv.near = 0.02
	fpv.fov = vertical_fov_degrees
	fpv.keep_aspect = Camera3D.KEEP_HEIGHT
	chase = Camera3D.new()
	add_child(chase)
	chase.near = 0.05
	adjust_tilt(0)
	reset_follow()
	fpv.make_current()

func adjust_tilt(amount: float) -> void:
	tilt_degrees = clampf(tilt_degrees+amount, 0,45)
	fpv.rotation.x = deg_to_rad(tilt_degrees)

func toggle() -> void:
	if fpv.current:
		reset_follow()
		chase.make_current()
	else:
		fpv.make_current()

func reset_follow() -> void:
	chase.global_position = body.global_position + Vector3(0,1.2,2.5)
	chase.look_at(body.global_position)

func _process(dt: float) -> void:
	if chase != null and chase.current:
		chase.global_position = chase.global_position.lerp(body.global_position+Vector3(0,1.2,2.5), 1-exp(-minf(dt,0.1)*8))
		if chase.global_position.distance_to(body.global_position) > 0.01:
			chase.look_at(body.global_position)
