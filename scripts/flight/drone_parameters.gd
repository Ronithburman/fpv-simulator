class_name DroneParameters
extends Resource
## SI units. Defaults are provisional, not measured hardware data.
const PHYSICS_HZ: int = 120
const TEST_STEP_S: float = 1.0 / PHYSICS_HZ

@export var mass_kg: float = 0.650
@export var motor_diagonal_m: float = 0.220
@export var propeller_diameter_m: float = 0.127
@export var inertia_kg_m2: Vector3 = Vector3(0.0020, 0.0035, 0.0016)
@export var max_motor_thrust_n: float = 8.0
@export var reaction_torque_per_thrust_m: float = 0.012
@export var spool_up_s: float = 0.040
@export var spool_down_s: float = 0.060
@export var air_density_kg_m3: float = 1.225
@export var drag_area_m2: Vector3 = Vector3(0.012, 0.025, 0.010)
@export var angular_drag_nm_s: Vector3 = Vector3(0.0002, 0.0002, 0.0002)

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	for property in ["mass_kg", "motor_diagonal_m", "propeller_diameter_m", "max_motor_thrust_n", "reaction_torque_per_thrust_m", "spool_up_s", "spool_down_s"]:
		var value: float = get(property)
		if not is_finite(value) or value <= 0.0:
			errors.append(property + " must be finite and positive")
	for axis in 3:
		if not is_finite(inertia_kg_m2[axis]) or inertia_kg_m2[axis] <= 0.0:
			errors.append("Inertia components must be finite and positive")
		if not is_finite(drag_area_m2[axis]) or drag_area_m2[axis] < 0.0:
			errors.append("Drag areas must be finite and nonnegative")
		if not is_finite(angular_drag_nm_s[axis]) or angular_drag_nm_s[axis] < 0.0:
			errors.append("Angular drag must be finite and nonnegative")
	if not is_finite(air_density_kg_m3) or air_density_kg_m3 < 0.0:
		errors.append("Air density must be finite and nonnegative")
	if inertia_kg_m2.is_finite():
		for axis in 3:
			if inertia_kg_m2[axis] > inertia_kg_m2[(axis + 1) % 3] + inertia_kg_m2[(axis + 2) % 3]:
				errors.append("Principal inertia must satisfy triangle inequalities")
	if is_finite(propeller_diameter_m) and is_finite(motor_diagonal_m) and propeller_diameter_m > motor_diagonal_m / sqrt(2.0):
		errors.append("Propellers overlap for square Quad-X geometry")
	return errors
