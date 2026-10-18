extends Node3D
## Presentation only. Dimensions do not set body mass, inertia or collision.
@export var motor_diagonal_m: float = 0.220
@export var propeller_diameter_m: float = 0.127
@export var fuselage_size_m := Vector3(0.10, 0.045, 0.15)

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.45, 0.47, 0.48)
	var body := BoxMesh.new()
	body.size = fuselage_size_m
	add_mesh(body, Vector3.ZERO, material)
	for position_m in FlightConventions.motor_positions(motor_diagonal_m):
		var arm := BoxMesh.new()
		arm.size = Vector3(0.012, 0.012, position_m.length())
		var arm_node := add_mesh(arm, position_m / 2.0, material)
		# Local arm direction: parent translation/rotation must not affect geometry.
		arm_node.basis = Basis.looking_at(position_m.normalized())
		var prop := CylinderMesh.new()
		prop.top_radius = propeller_diameter_m / 2.0
		prop.bottom_radius = prop.top_radius
		prop.height = 0.003
		prop.radial_segments = 16
		add_mesh(prop, position_m + Vector3(0, 0.012, 0), material)

func add_mesh(mesh: Mesh, offset: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	instance.position = offset
	return instance
